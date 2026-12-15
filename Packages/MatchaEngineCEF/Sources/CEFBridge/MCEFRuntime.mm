#import "CEFBridge.h"

#include <crt_externs.h>

#include "MCEFBrowsers.h"
#include "MCEFContext.h"
#include "MCEFMessagePump.h"
#include "MCEFSchemes.h"
#include "include/cef_app.h"
#include "include/wrapper/cef_library_loader.h"

namespace {

// The browser process's side of CEF: its work goes through the app's run loop.
class MatchaApp : public CefApp, public CefBrowserProcessHandler {
 public:
  CefRefPtr<CefBrowserProcessHandler> GetBrowserProcessHandler() override { return this; }

  void OnRegisterCustomSchemes(CefRawPtr<CefSchemeRegistrar> registrar) override { mcef::RegisterSchemes(registrar); }

  void OnScheduleMessagePumpWork(int64_t delay_ms) override { mcef::ScheduleWork(delay_ms); }

 private:
  IMPLEMENT_REFCOUNTING(MatchaApp);
};

// Loaded once, kept for the life of the process: CEF can't be loaded again after it stopped.
CefScopedLibraryLoader* library = nullptr;
bool running = false;

}  // namespace

@implementation MCEFRuntime

+ (BOOL)startWithRootCachePath:(NSString*)rootCachePath locale:(NSString*)locale languages:(NSString*)languages {
  if (running || library != nullptr) {
    return running;
  }
  library = new CefScopedLibraryLoader();
  if (!library->LoadInMain()) {
    NSLog(@"CEF: framework not found in the app's bundle");
    return NO;
  }
  CefMainArgs args(*_NSGetArgc(), *_NSGetArgv());
  CefSettings settings;
  settings.external_message_pump = true;
  settings.no_sandbox = false;
  CefString(&settings.root_cache_path) = rootCachePath.UTF8String;
  // The engine's own pages (without a profile of the app) keep their data on disk.
  CefString(&settings.cache_path) = [rootCachePath stringByAppendingPathComponent:@"Default"].UTF8String;
  CefString(&settings.log_file) = [rootCachePath stringByAppendingPathComponent:@"cef.log"].UTF8String;
  settings.log_severity = LOGSEVERITY_WARNING;
  if (locale.length > 0) {
    CefString(&settings.locale) = locale.UTF8String;
  }
  CefString(&settings.accept_language_list) = languages.UTF8String;
  CefRefPtr<MatchaApp> app(new MatchaApp());
  if (!CefInitialize(args, settings, app.get(), nullptr)) {
    NSLog(@"CEF: initialization failed (code %d)", CefGetExitCode());
    return NO;
  }
  running = true;
  mcef::ScheduleWork(0);
  return YES;
}

+ (BOOL)isRunning {
  return running;
}

+ (void)shutdown {
  if (!running) {
    return;
  }
  // The app is quitting: pages close without asking it (`DoClose`), and CEF's work runs here, the app's run loop
  // included (closing a page's native view goes through it), until the last one is gone.
  mcef::SetQuitting();
  mcef::StopPump();
  for (const auto& browser : std::vector<CefRefPtr<CefBrowser>>(mcef::LiveBrowsers())) {
    browser->GetHost()->CloseBrowser(true);
  }
  NSDate* deadline = [NSDate dateWithTimeIntervalSinceNow:3];
  while (!mcef::LiveBrowsers().empty() && deadline.timeIntervalSinceNow > 0) {
    // The views removed are released in each round.
    @autoreleasepool {
      CefDoMessageLoopWork();
      [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
  }
  running = false;
  // CEF stops the process if a page is still open when it shuts down: the app quits without stopping it then.
  if (!mcef::LiveBrowsers().empty()) {
    NSLog(@"CEF: %zu pages still open at quit, CEF not shut down", mcef::LiveBrowsers().size());
    return;
  }
  [MCEFContext releaseAll];
  CefShutdown();
}

@end
