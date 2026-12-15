// What CEF reports about one browser, handed to its view's delegate on the main thread (CEF's UI thread).
#pragma once

#import "CEFBridge.h"

#include <map>
#include <mutex>
#include <set>

#include "include/cef_client.h"
#include "include/cef_devtools_message_observer.h"
#include "include/cef_registration.h"
#include "include/cef_x509_certificate.h"

namespace mcef {

class Client : public CefClient,
               public CefDisplayHandler,
               public CefLoadHandler,
               public CefLifeSpanHandler,
               public CefFindHandler,
               public CefRequestHandler,
               public CefJSDialogHandler,
               public CefDialogHandler,
               public CefPermissionHandler,
               public CefDownloadHandler,
               public CefDevToolsMessageObserver {
 public:
  explicit Client(MCEFBrowserView* view);

  CefRefPtr<CefBrowser> browser() const { return browser_; }

  CefRefPtr<CefDisplayHandler> GetDisplayHandler() override { return this; }
  CefRefPtr<CefLoadHandler> GetLoadHandler() override { return this; }
  CefRefPtr<CefLifeSpanHandler> GetLifeSpanHandler() override { return this; }
  CefRefPtr<CefFindHandler> GetFindHandler() override { return this; }
  CefRefPtr<CefRequestHandler> GetRequestHandler() override { return this; }
  CefRefPtr<CefJSDialogHandler> GetJSDialogHandler() override { return this; }
  CefRefPtr<CefDialogHandler> GetDialogHandler() override { return this; }
  CefRefPtr<CefPermissionHandler> GetPermissionHandler() override { return this; }
  CefRefPtr<CefDownloadHandler> GetDownloadHandler() override { return this; }

  /// CEF makes the browser in `view` a little later, without keeping it: kept until then.
  void AwaitBrowser(MCEFBrowserView* view) { awaited_view_ = view; }
  /// The app closes the browser: CEF may close it, never asking the page's events.
  void WillClose() { closing_ = true; }
  /// `url` was turned into a download by the app: it starts without asking again.
  void StartDownload(const std::string& url);
  /// The app allowed a navigation after CEF asked (it was cancelled meanwhile): loads it, without asking again.
  void AllowLater(const std::string& url);
  void CancelDownload(uint32_t identifier);

  // Navigation and windows (MCEFClient+Requests.mm).
  bool OnBeforeBrowse(CefRefPtr<CefBrowser> browser,
                      CefRefPtr<CefFrame> frame,
                      CefRefPtr<CefRequest> request,
                      bool user_gesture,
                      bool is_redirect) override;
  bool OnOpenURLFromTab(CefRefPtr<CefBrowser> browser,
                        CefRefPtr<CefFrame> frame,
                        const CefString& target_url,
                        WindowOpenDisposition target_disposition,
                        bool user_gesture) override;
  bool OnBeforePopup(CefRefPtr<CefBrowser> browser,
                     CefRefPtr<CefFrame> frame,
                     int popup_id,
                     const CefString& target_url,
                     const CefString& target_frame_name,
                     WindowOpenDisposition target_disposition,
                     bool user_gesture,
                     const CefPopupFeatures& popupFeatures,
                     CefWindowInfo& windowInfo,
                     CefRefPtr<CefClient>& client,
                     CefBrowserSettings& settings,
                     CefRefPtr<CefDictionaryValue>& extra_info,
                     bool* no_javascript_access) override;
  bool DoClose(CefRefPtr<CefBrowser> browser) override;
  bool GetAuthCredentials(CefRefPtr<CefBrowser> browser,
                          const CefString& origin_url,
                          bool isProxy,
                          const CefString& host,
                          int port,
                          const CefString& realm,
                          const CefString& scheme,
                          CefRefPtr<CefAuthCallback> callback) override;
  bool OnCertificateError(CefRefPtr<CefBrowser> browser,
                          cef_errorcode_t cert_error,
                          const CefString& request_url,
                          CefRefPtr<CefSSLInfo> ssl_info,
                          CefRefPtr<CefCallback> callback) override;
  void OnRenderProcessTerminated(CefRefPtr<CefBrowser> browser,
                                 TerminationStatus status,
                                 int error_code,
                                 const CefString& error_string) override;
  void OnLoadError(CefRefPtr<CefBrowser> browser,
                   CefRefPtr<CefFrame> frame,
                   ErrorCode errorCode,
                   const CefString& errorText,
                   const CefString& failedUrl) override;

  // Dialogs and permissions (MCEFClient+Dialogs.mm).
  bool OnJSDialog(CefRefPtr<CefBrowser> browser,
                  const CefString& origin_url,
                  JSDialogType dialog_type,
                  const CefString& message_text,
                  const CefString& default_prompt_text,
                  CefRefPtr<CefJSDialogCallback> callback,
                  bool& suppress_message) override;
  bool OnBeforeUnloadDialog(CefRefPtr<CefBrowser> browser,
                            const CefString& message_text,
                            bool is_reload,
                            CefRefPtr<CefJSDialogCallback> callback) override;
  bool OnFileDialog(CefRefPtr<CefBrowser> browser,
                    FileDialogMode mode,
                    const CefString& title,
                    const CefString& default_file_path,
                    const std::vector<CefString>& accept_filters,
                    const std::vector<CefString>& accept_extensions,
                    const std::vector<CefString>& accept_descriptions,
                    CefRefPtr<CefFileDialogCallback> callback) override;
  bool OnRequestMediaAccessPermission(CefRefPtr<CefBrowser> browser,
                                      CefRefPtr<CefFrame> frame,
                                      const CefString& requesting_origin,
                                      uint32_t requested_permissions,
                                      CefRefPtr<CefMediaAccessCallback> callback) override;
  bool OnShowPermissionPrompt(CefRefPtr<CefBrowser> browser,
                              uint64_t prompt_id,
                              const CefString& requesting_origin,
                              uint32_t requested_permissions,
                              CefRefPtr<CefPermissionPromptCallback> callback) override;

  // Downloads (MCEFClient+Downloads.mm).
  bool CanDownload(CefRefPtr<CefBrowser> browser, const CefString& url, const CefString& request_method) override;
  bool OnBeforeDownload(CefRefPtr<CefBrowser> browser,
                        CefRefPtr<CefDownloadItem> download_item,
                        const CefString& suggested_name,
                        CefRefPtr<CefBeforeDownloadCallback> callback) override;
  void OnDownloadUpdated(CefRefPtr<CefBrowser> browser,
                         CefRefPtr<CefDownloadItem> download_item,
                         CefRefPtr<CefDownloadItemCallback> callback) override;

  /// Runs a DevTools method in a session (empty: the page's); `completion` gets its result, or nil.
  void RunDevToolsMethod(NSString* method,
                         NSDictionary* parameters,
                         NSString* session,
                         void (^completion)(NSDictionary* result));
  /// Starts a find; `completion` gets the final count of matches. A find already running ends with no match.
  void Find(const std::string& text, bool backwards, void (^completion)(int matches));
  void StopFinding();

  void OnAfterCreated(CefRefPtr<CefBrowser> browser) override;
  void OnBeforeClose(CefRefPtr<CefBrowser> browser) override;
  void OnAddressChange(CefRefPtr<CefBrowser> browser, CefRefPtr<CefFrame> frame, const CefString& url) override;
  void OnTitleChange(CefRefPtr<CefBrowser> browser, const CefString& title) override;
  void OnLoadingProgressChange(CefRefPtr<CefBrowser> browser, double progress) override;
  void OnLoadingStateChange(CefRefPtr<CefBrowser> browser, bool isLoading, bool canGoBack, bool canGoForward) override;
  void OnLoadStart(CefRefPtr<CefBrowser> browser, CefRefPtr<CefFrame> frame, TransitionType transition_type) override;
  void OnMediaAccessChange(CefRefPtr<CefBrowser> browser, bool has_video_access, bool has_audio_access) override;
  void OnFindResult(CefRefPtr<CefBrowser> browser,
                    int identifier,
                    int count,
                    const CefRect& selectionRect,
                    int activeMatchOrdinal,
                    bool finalUpdate) override;
  bool OnDevToolsMessage(CefRefPtr<CefBrowser> browser, const void* message, size_t message_size) override;

  // Pages of the app's own (MCEFClient+Resources.mm).
  void ServeResources(MCEFResource* (^provider)(NSString* url)) { resource_provider_ = [provider copy]; }
  /// The blocker, changed at any time (MCEFClient+Filter.mm).
  void SetRequestFilter(MCEFRequestFilter filter);
  MCEFRequestFilter request_filter();
  CefRefPtr<CefResourceRequestHandler> GetResourceRequestHandler(CefRefPtr<CefBrowser> browser,
                                                                 CefRefPtr<CefFrame> frame,
                                                                 CefRefPtr<CefRequest> request,
                                                                 bool is_navigation,
                                                                 bool is_download,
                                                                 const CefString& request_initiator,
                                                                 bool& disable_default_handling) override;

 private:
  __weak MCEFBrowserView* view_;
  MCEFBrowserView* awaited_view_ = nil;
  CefRefPtr<CefBrowser> browser_;
  CefRefPtr<CefRegistration> devtools_registration_;
  struct DevToolsCall {
    std::string session;
    void (^completion)(NSDictionary*);
  };
  std::map<int, DevToolsCall> devtools_calls_;
  /// Set before the first load, then only read (CEF's IO thread).
  MCEFResource* (^resource_provider_)(NSString* url) = nil;
  std::mutex filter_lock_;
  MCEFRequestFilter request_filter_ = nil;
  int next_devtools_id_ = 1;
  std::string find_text_;
  void (^find_completion_)(int matches) = nil;
  bool closing_ = false;
  /// A navigation allowed later (the app answered after CEF asked): it goes ahead without asking again.
  std::string allowed_url_;
  std::set<std::string> approved_downloads_;
  std::set<uint32_t> canceled_downloads_;
  std::map<uint32_t, CefRefPtr<CefDownloadItemCallback>> download_callbacks_;

  IMPLEMENT_REFCOUNTING(Client);
};

}  // namespace mcef

@interface MCEFBrowserView (Client)
/// CEF made the browser: what was asked before is done now.
- (void)browserWasCreated;
/// The view's client, for a window CEF makes for it.
- (CefRefPtr<mcef::Client>)client;
@end

namespace mcef {

/// A CEF string as a Foundation string; nil when empty.
NSString* String(const CefString& value);
/// Asks `client`'s blocker about each request, redirections included.
CefRefPtr<CefResourceRequestHandler> MakeRequestFilter(CefRefPtr<Client> client);
/// What CEF knows of `frame`.
MCEFFrameInfo* FrameInfo(CefRefPtr<CefFrame> frame);
/// A certificate and its issuers, DER encoded.
NSArray<NSData*>* CertificateChain(CefRefPtr<CefX509Certificate> certificate);

}  // namespace mcef
