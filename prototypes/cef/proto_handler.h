// Client of the prototype's page: drives the DevTools protocol that makes the app's world, and checks what comes back.
#ifndef MATCHA_PROTO_HANDLER_H_
#define MATCHA_PROTO_HANDLER_H_

#include <map>
#include <set>
#include <string>

#include "include/cef_client.h"
#include "include/cef_devtools_message_observer.h"
#include "include/cef_values.h"

class ProtoHandler : public CefClient,
                     public CefLifeSpanHandler,
                     public CefDisplayHandler,
                     public CefLoadHandler,
                     public CefDevToolsMessageObserver {
 public:
  explicit ProtoHandler(std::string url);

  CefRefPtr<CefLifeSpanHandler> GetLifeSpanHandler() override { return this; }
  CefRefPtr<CefDisplayHandler> GetDisplayHandler() override { return this; }
  CefRefPtr<CefLoadHandler> GetLoadHandler() override { return this; }

  void OnAfterCreated(CefRefPtr<CefBrowser> browser) override;
  void OnBeforeClose(CefRefPtr<CefBrowser> browser) override;
  bool OnConsoleMessage(CefRefPtr<CefBrowser> browser,
                        cef_log_severity_t level,
                        const CefString& message,
                        const CefString& source,
                        int line) override;
  void OnLoadError(CefRefPtr<CefBrowser> browser,
                   CefRefPtr<CefFrame> frame,
                   ErrorCode error_code,
                   const CefString& error_text,
                   const CefString& failed_url) override;
  void OnLoadEnd(CefRefPtr<CefBrowser> browser, CefRefPtr<CefFrame> frame, int http_status_code) override;
  void OnTitleChange(CefRefPtr<CefBrowser> browser, const CefString& title) override;
  bool OnDevToolsMessage(CefRefPtr<CefBrowser> browser, const void* message, size_t message_size) override;

 private:
  struct Context {
    std::string session;
    std::string name;
    std::string type;
    std::string frame;
    bool is_default = false;
  };

  int Send(const std::string& session, const std::string& method, CefRefPtr<CefDictionaryValue> params);
  void SetUpSession(const std::string& session);
  void Finish();

  const std::string url_;
  CefRefPtr<CefBrowser> browser_;
  CefRefPtr<CefRegistration> registration_;
  int next_id_ = 1;
  int script_message_ = 0;
  bool loaded_ = false;
  std::map<std::string, Context> contexts_;
  std::set<std::string> attached_frames_;

  // What the run found.
  bool main_frame_message_ = false;
  bool main_frame_from_isolated_world_ = false;
  bool same_origin_frame_message_ = false;
  bool other_site_frame_message_ = false;
  bool message_from_page_world_ = false;
  bool reply_seen_ = false;
  std::string page_view_;

  IMPLEMENT_REFCOUNTING(ProtoHandler);
};

#endif  // MATCHA_PROTO_HANDLER_H_
