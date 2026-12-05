// The helper apps of the Chromium version (pages, GPU, network, plugins, alerts): CEF runs each kind of process in a
// copy of this program, inside the app's bundle. The sandbox starts before the framework is loaded.
#include "MCEFSchemes.h"
#include "include/cef_app.h"
#include "include/cef_sandbox_mac.h"
#include "include/wrapper/cef_library_loader.h"

namespace {

// Every process knows the app's scheme.
class HelperApp : public CefApp {
 public:
  void OnRegisterCustomSchemes(CefRawPtr<CefSchemeRegistrar> registrar) override { mcef::RegisterSchemes(registrar); }

 private:
  IMPLEMENT_REFCOUNTING(HelperApp);
};

}  // namespace

int main(int argc, char* argv[]) {
  CefScopedSandboxContext sandbox_context;
  if (!sandbox_context.Initialize(argc, argv)) {
    return 1;
  }
  CefScopedLibraryLoader library_loader;
  if (!library_loader.LoadInHelper()) {
    return 1;
  }
  CefMainArgs main_args(argc, argv);
  return CefExecuteProcess(main_args, new HelperApp(), nullptr);
}
