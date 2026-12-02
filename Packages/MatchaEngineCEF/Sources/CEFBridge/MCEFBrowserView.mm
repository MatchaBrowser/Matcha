#import "CEFBridge.h"

#include <cmath>

#include "MCEFClient.h"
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
}

- (instancetype)initWithFrame:(NSRect)frame {
  return [self initWithFrame:frame createsBrowser:YES];
}

+ (instancetype)popupView {
  return [[self alloc] initWithFrame:NSZeroRect createsBrowser:NO];
}

// Without a browser of its own, the view waits for the one CEF makes for a window (`OnBeforePopup`).
- (instancetype)initWithFrame:(NSRect)frame createsBrowser:(BOOL)createsBrowser {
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
      CefBrowserHost::CreateBrowser(info, _client, "about:blank", settings, nullptr, nullptr);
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
  if (_zoomFactor != 1) {
    self.zoomFactor = _zoomFactor;
  }
  if (_pendingURL != nil) {
    NSString* url = _pendingURL;
    _pendingURL = nil;
    [self loadURL:url];
  }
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
  if (auto browser = [self browser]) {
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
               completion:(void (^)(NSDictionary<NSString*, id>* _Nullable result))completion {
  CefRefPtr<CefDictionaryValue> values;
  if (parameters.count > 0) {
    NSData* json = [NSJSONSerialization dataWithJSONObject:parameters options:0 error:nil];
    CefRefPtr<CefValue> parsed = json ? CefParseJSON(json.bytes, json.length, JSON_PARSER_RFC) : nullptr;
    values = parsed ? parsed->GetDictionary() : nullptr;
    if (!values) {
      completion(nil);
      return;
    }
  }
  _client->RunDevToolsMethod(method.UTF8String, values, ^(NSData* _Nullable result) {
    id object = result ? [NSJSONSerialization JSONObjectWithData:result options:0 error:nil] : nil;
    completion([object isKindOfClass:[NSDictionary class]] ? object : nil);
  });
}

@end
