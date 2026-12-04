// The prototype's app: a window of our own whose content view, like Matcha's card, holds the CEF page (task 15.1).
#import <Cocoa/Cocoa.h>

#include "include/cef_app.h"
#include "include/cef_application_mac.h"
#include "include/cef_command_line.h"
#include "include/wrapper/cef_library_loader.h"
#include "proto_handler.h"

// CEF needs its NSApplication to say when it is sending an event.
@interface ProtoApplication : NSApplication <CefAppProtocol> {
 @private
  BOOL handlingSendEvent_;
}
@end

@implementation ProtoApplication
- (BOOL)isHandlingSendEvent {
  return handlingSendEvent_;
}

- (void)setHandlingSendEvent:(BOOL)handlingSendEvent {
  handlingSendEvent_ = handlingSendEvent;
}

- (void)sendEvent:(NSEvent*)event {
  CefScopedSendingEvent sendingEventScoper;
  [super sendEvent:event];
}
@end

namespace {

NSWindow* window = nil;

// Makes the window and its card, then the page in the card, once CEF is ready.
class ProtoApp : public CefApp, public CefBrowserProcessHandler {
 public:
  explicit ProtoApp(std::string url) : url_(url) {}

  CefRefPtr<CefBrowserProcessHandler> GetBrowserProcessHandler() override { return this; }

  // No Keychain prompt for the cookie key: a prototype keeps nothing.
  void OnBeforeCommandLineProcessing(const CefString& process_type, CefRefPtr<CefCommandLine> command_line) override {
    command_line->AppendSwitch("use-mock-keychain");
  }

  void OnContextInitialized() override {
    const NSRect frame = NSMakeRect(200, 200, 900, 650);
    window = [[NSWindow alloc] initWithContentRect:frame
                                         styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskResizable
                                           backing:NSBackingStoreBuffered
                                             defer:NO];
    window.title = @"Matcha — prototype CEF";
    window.releasedWhenClosed = NO;
    NSView* card = [[NSView alloc] initWithFrame:NSInsetRect(((NSView*)window.contentView).bounds, 12, 12)];
    card.wantsLayer = YES;
    card.layer.cornerRadius = 10;
    card.layer.masksToBounds = YES;
    card.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [window.contentView addSubview:card];
    [window makeKeyAndOrderFront:nil];

    CefWindowInfo info;
    info.SetAsChild(CAST_NSVIEW_TO_CEF_WINDOW_HANDLE(card),
                    CefRect(0, 0, static_cast<int>(card.bounds.size.width), static_cast<int>(card.bounds.size.height)));
    // Asked for on purpose: CEF's headers say a page in a view of ours is always Alloy.
    info.runtime_style = CEF_RUNTIME_STYLE_CHROME;
    CefBrowserSettings settings;
    CefBrowserHost::CreateBrowser(info, new ProtoHandler(url_), "about:blank", settings, nullptr, nullptr);
  }

 private:
  const std::string url_;
  IMPLEMENT_REFCOUNTING(ProtoApp);
};

}  // namespace

int main(int argc, char* argv[]) {
  CefScopedLibraryLoader library_loader;
  if (!library_loader.LoadInMain()) {
    return 1;
  }
  CefMainArgs main_args(argc, argv);
  @autoreleasepool {
    [ProtoApplication sharedApplication];
    CefRefPtr<CefCommandLine> command_line = CefCommandLine::CreateCommandLine();
    command_line->InitFromArgv(argc, argv);
    CefSettings settings;
    settings.no_sandbox = true;
    // A cache of its own, out of the user's data.
    NSString* cache = [NSTemporaryDirectory() stringByAppendingPathComponent:@"matcha-cef-proto"];
    CefString(&settings.root_cache_path) = cache.UTF8String;
    CefRefPtr<ProtoApp> app(new ProtoApp(command_line->GetSwitchValue("url")));
    if (!CefInitialize(main_args, settings, app.get(), nullptr)) {
      return CefGetExitCode();
    }
    CefRunMessageLoop();
    CefShutdown();
  }
  return 0;
}
