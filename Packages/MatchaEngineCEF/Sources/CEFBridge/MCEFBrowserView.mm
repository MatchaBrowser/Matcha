#import "CEFBridge.h"

#include <cmath>

#include "MCEFClient.h"
#include "MCEFContext.h"
#include "include/cef_browser.h"
#include "include/cef_parser.h"

namespace {

// CEF's zoom levels: each step multiplies the size by 1.2.
constexpr double kZoomStep = 1.2;

}  // namespace

@implementation MCEFBrowserView {
  CefRefPtr<mcef::Client> _client;
  NSString* _pendingURL;
  double _zoomFactor;
  BOOL _closed;
  // The app's scripts are installed: addresses load at once.
  BOOL _loads;
}

- (instancetype)initWithFrame:(NSRect)frame {
  return [self initWithFrame:frame context:nil createsBrowser:YES];
}

+ (instancetype)popupView {
  return [[self alloc] initWithFrame:NSZeroRect context:nil createsBrowser:NO];
}

// Without a browser of its own, the view waits for the one CEF makes for a window (`OnBeforePopup`).
- (instancetype)initWithFrame:(NSRect)frame context:(MCEFContext*)context createsBrowser:(BOOL)createsBrowser {
  self = [super initWithFrame:frame];
  if (self) {
    _zoomFactor = 1;
    _client = new mcef::Client(self);
    if (createsBrowser && MCEFRuntime.isRunning) {
      CefWindowInfo info;
      info.SetAsChild(CAST_NSVIEW_TO_CEF_WINDOW_HANDLE(self),
                      CefRect(0, 0, static_cast<int>(NSWidth(frame)), static_cast<int>(NSHeight(frame))));
      // A page in a view of the app is always in Alloy style (CEF's headers, prototype 15.1).
      info.runtime_style = CEF_RUNTIME_STYLE_ALLOY;
      CefBrowserSettings settings;
      _client->AwaitBrowser(self);
      if (!CefBrowserHost::CreateBrowser(info, _client, "about:blank", settings, nullptr, [context context])) {
        _client->AwaitBrowser(nil);
      }
    }
  }
  return self;
}

- (void)dealloc {
  [self close];
}

- (CefRefPtr<mcef::Client>)client {
  return _client;
}

- (CefRefPtr<CefBrowser>)browser {
  return _closed ? nullptr : _client->browser();
}

- (void)browserWasCreated {
  // CEF made its view with the size ours had when the browser was asked for, which a window may have changed since.
  [self resizeSubviewsWithOldSize:self.bounds.size];
  if (_zoomFactor != 1) {
    self.zoomFactor = _zoomFactor;
  }
  if (self.delegate != nil) {
    [self.delegate browserDidStart];
  } else {
    [self startLoading];
  }
}

- (void)startLoading {
  _loads = YES;
  if (_pendingURL != nil) {
    NSString* url = _pendingURL;
    _pendingURL = nil;
    [self loadURL:url];
  }
}

- (void)setRequestFilter:(MCEFRequestFilter)requestFilter {
  _requestFilter = [requestFilter copy];
  _client->SetRequestFilter(_requestFilter);
}

- (void)setResourceProvider:(MCEFResource* (^)(NSString*))resourceProvider {
  _resourceProvider = [resourceProvider copy];
  _client->ServeResources(_resourceProvider);
}

// The keyboard goes to the page: CEF's own view inside this one.
- (BOOL)acceptsFirstResponder {
  return YES;
}

- (BOOL)becomeFirstResponder {
  NSView* browserView = self.subviews.firstObject;
  if (browserView != nil && self.window != nil) {
    return [self.window makeFirstResponder:browserView];
  }
  return [super becomeFirstResponder];
}

// CEF's view follows ours.
- (void)resizeSubviewsWithOldSize:(NSSize)oldSize {
  for (NSView* subview in self.subviews) {
    subview.frame = self.bounds;
  }
}

- (void)loadURL:(NSString*)url {
  auto browser = [self browser];
  if (browser && _loads) {
    browser->GetMainFrame()->LoadURL(url.UTF8String);
  } else if (!_closed) {
    _pendingURL = [url copy];
  }
}

- (void)goBack {
  if (auto browser = [self browser]) {
    browser->GoBack();
  }
}

- (void)goForward {
  if (auto browser = [self browser]) {
    browser->GoForward();
  }
}

- (void)reload {
  if (auto browser = [self browser]) {
    browser->Reload();
  }
}

- (void)reloadIgnoringCache {
  if (auto browser = [self browser]) {
    browser->ReloadIgnoreCache();
  }
}

- (void)stopLoading {
  if (auto browser = [self browser]) {
    browser->StopLoad();
  }
}

- (double)zoomFactor {
  return _zoomFactor;
}

- (void)setZoomFactor:(double)zoomFactor {
  _zoomFactor = zoomFactor > 0 ? zoomFactor : 1;
  if (auto browser = [self browser]) {
    browser->GetHost()->SetZoomLevel(std::log(_zoomFactor) / std::log(kZoomStep));
  }
}

- (void)close {
  if (_closed) {
    return;
  }
  _closed = YES;
  _pendingURL = nil;
  _client->WillClose();
  if (auto browser = _client->browser()) {
    browser->GetHost()->CloseBrowser(true);
  }
}

// MARK: History and security

- (NSString*)displayedEntryURL {
  auto browser = [self browser];
  auto entry = browser ? browser->GetHost()->GetVisibleNavigationEntry() : nullptr;
  if (!entry || !entry->IsValid() || entry->GetURL().empty()) {
    return nil;
  }
  return [NSString stringWithUTF8String:entry->GetURL().ToString().c_str()];
}

- (MCEFSecurity*)displayedEntrySecurity {
  auto browser = [self browser];
  auto entry = browser ? browser->GetHost()->GetVisibleNavigationEntry() : nullptr;
  auto status = entry && entry->IsValid() ? entry->GetSSLStatus() : nullptr;
  if (!status) {
    return nil;
  }
  NSArray<NSData*>* chain = mcef::CertificateChain(status->GetX509Certificate());
  const bool insecure = (status->GetContentStatus() &
                         (SSL_CONTENT_DISPLAYED_INSECURE_CONTENT | SSL_CONTENT_RAN_INSECURE_CONTENT)) != 0;
  return [[MCEFSecurity alloc] initWithSecure:status->IsSecureConnection() insecureContent:insecure chain:chain];
}

- (NSArray<NSString*>*)historyURLsWithCurrentIndex:(NSInteger*)currentIndex {
  // CEF visits the entries at once, in order.
  class Visitor : public CefNavigationEntryVisitor {
   public:
    bool Visit(CefRefPtr<CefNavigationEntry> entry, bool current, int index, int total) override {
      urls.push_back(entry->GetURL().ToString());
      if (current) {
        current_index = index;
      }
      return true;
    }
    std::vector<std::string> urls;
    int current_index = -1;

   private:
    IMPLEMENT_REFCOUNTING(Visitor);
  };
  NSMutableArray<NSString*>* urls = [NSMutableArray array];
  *currentIndex = -1;
  auto browser = [self browser];
  if (!browser) {
    return urls;
  }
  CefRefPtr<Visitor> visitor = new Visitor();
  browser->GetHost()->GetNavigationEntries(visitor, false);
  for (const auto& url : visitor->urls) {
    [urls addObject:[NSString stringWithUTF8String:url.c_str()]];
  }
  *currentIndex = visitor->current_index;
  return urls;
}

// MARK: Find, sound, DevTools

- (void)findText:(NSString*)text backwards:(BOOL)backwards completion:(void (^)(BOOL found))completion {
  _client->Find(text.UTF8String, backwards, ^(int matches) {
    completion(matches > 0);
  });
}

- (void)stopFinding {
  _client->StopFinding();
}

- (BOOL)audioMuted {
  auto browser = [self browser];
  return browser ? browser->GetHost()->IsAudioMuted() : NO;
}

- (void)setAudioMuted:(BOOL)audioMuted {
  if (auto browser = [self browser]) {
    browser->GetHost()->SetAudioMuted(audioMuted);
  }
}

- (void)startDownload:(NSString*)url {
  _client->StartDownload(url.UTF8String);
}

- (void)cancelDownload:(uint32_t)identifier {
  _client->CancelDownload(identifier);
}

/// The app allowed, after CEF asked, a navigation of the main frame: it loads now.
- (void)allowNavigationLater:(NSString*)url {
  _client->AllowLater(url.UTF8String);
}

- (void)runDevToolsMethod:(NSString*)method
               parameters:(NSDictionary<NSString*, id>*)parameters
                  session:(NSString*)session
               completion:(void (^)(NSDictionary<NSString*, id>* _Nullable result))completion {
  _client->RunDevToolsMethod(method, parameters, session, completion);
}

@end
