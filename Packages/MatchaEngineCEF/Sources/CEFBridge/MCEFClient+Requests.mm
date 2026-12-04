// Navigations, windows, logins, certificates and the page's end: what the page asks, handed to the view's events.
#include "MCEFClient.h"

#include "MCEFBrowsers.h"

namespace mcef {
namespace {

MCEFTransition Transition(cef_transition_type_t type, bool user_gesture) {
  if (type & TT_FORWARD_BACK_FLAG) {
    return MCEFTransitionBackForward;
  }
  switch (type & TT_SOURCE_MASK) {
    case TT_LINK:
      return user_gesture ? MCEFTransitionLink : MCEFTransitionOther;
    case TT_FORM_SUBMIT:
      return MCEFTransitionForm;
    case TT_RELOAD:
      return MCEFTransitionReload;
    default:
      return MCEFTransitionOther;
  }
}

// The keys behind a link opened elsewhere, as Chromium chose where (⌘: background tab, ⌘⇧: foreground tab, ⇧: new
// window, ⌥: download).
MCEFModifiers Modifiers(cef_window_open_disposition_t disposition) {
  switch (disposition) {
    case CEF_WOD_NEW_BACKGROUND_TAB:
      return MCEFModifierCommand;
    case CEF_WOD_NEW_FOREGROUND_TAB:
      return MCEFModifierCommand | MCEFModifierShift;
    case CEF_WOD_NEW_WINDOW:
      return MCEFModifierShift;
    case CEF_WOD_SAVE_TO_DISK:
      return MCEFModifierOption;
    default:
      return 0;
  }
}

}  // namespace

bool Client::OnBeforeBrowse(CefRefPtr<CefBrowser> browser,
                            CefRefPtr<CefFrame> frame,
                            CefRefPtr<CefRequest> request,
                            bool user_gesture,
                            bool is_redirect) {
  const std::string url = request->GetURL().ToString();
  id<MCEFBrowserEvents> events = view_.events;
  // A redirect follows a navigation already decided.
  if (closing_ || is_redirect || events == nil) {
    return false;
  }
  if (!allowed_url_.empty() && url == allowed_url_ && frame->IsMain()) {
    allowed_url_.clear();
    return false;
  }
  MCEFNavigationRequest* navigation =
      [[MCEFNavigationRequest alloc] initWithURL:String(url) ?: @""
                                           frame:FrameInfo(frame)
                                      transition:Transition(request->GetTransitionType(), user_gesture)
                                       modifiers:0
                                     userGesture:user_gesture
                                           width:0
                                          height:0];
  return ![events browserShouldNavigate:navigation];
}

void Client::AllowLater(const std::string& url) {
  allowed_url_ = url;
  if (browser_) {
    browser_->GetMainFrame()->LoadURL(url);
  }
}

bool Client::OnOpenURLFromTab(CefRefPtr<CefBrowser> browser,
                              CefRefPtr<CefFrame> frame,
                              const CefString& target_url,
                              WindowOpenDisposition target_disposition,
                              bool user_gesture) {
  id<MCEFBrowserEvents> events = view_.events;
  if (closing_ || events == nil) {
    return true;
  }
  MCEFNavigationRequest* navigation =
      [[MCEFNavigationRequest alloc] initWithURL:String(target_url) ?: @""
                                           frame:FrameInfo(frame)
                                      transition:user_gesture ? MCEFTransitionLink : MCEFTransitionOther
                                       modifiers:Modifiers(target_disposition)
                                     userGesture:user_gesture
                                           width:0
                                          height:0];
  // Allowed: the link opens in this page after all.
  return ![events browserShouldNavigate:navigation];
}

bool Client::OnBeforePopup(CefRefPtr<CefBrowser> browser,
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
                           bool* no_javascript_access) {
  id<MCEFBrowserEvents> events = view_.events;
  if (closing_ || events == nil) {
    return true;
  }
  // A plain `target=_blank` link comes as a foreground tab: only ⌘ (background tab) and ⌥ (download) are told apart.
  MCEFModifiers modifiers = 0;
  if (target_disposition == CEF_WOD_NEW_BACKGROUND_TAB || target_disposition == CEF_WOD_SAVE_TO_DISK) {
    modifiers = Modifiers(target_disposition);
  }
  MCEFNavigationRequest* request =
      [[MCEFNavigationRequest alloc] initWithURL:String(target_url) ?: @""
                                           frame:FrameInfo(frame)
                                      transition:user_gesture ? MCEFTransitionLink : MCEFTransitionOther
                                       modifiers:modifiers
                                     userGesture:user_gesture
                                           width:popupFeatures.widthSet ? popupFeatures.width : 0
                                          height:popupFeatures.heightSet ? popupFeatures.height : 0];
  MCEFBrowserView* popup = [events browserViewForWindow:request];
  if (popup == nil) {
    return true;
  }
  windowInfo.SetAsChild(CAST_NSVIEW_TO_CEF_WINDOW_HANDLE(popup),
                        CefRect(0, 0, static_cast<int>(NSWidth(popup.bounds)), static_cast<int>(NSHeight(popup.bounds))));
  windowInfo.runtime_style = CEF_RUNTIME_STYLE_ALLOY;
  [popup client]->AwaitBrowser(popup);
  client = [popup client];
  return false;
}

bool Client::DoClose(CefRefPtr<CefBrowser> browser) {
  if (closing_ || IsQuitting()) {
    // Never false: CEF would then close the app's window around the page. Without its view, the browser ends by itself.
    // Not on the main queue, which doesn't run while the app quits from one of its blocks.
    NSView* host = CAST_CEF_WINDOW_HANDLE_TO_NSVIEW(browser->GetHost()->GetWindowHandle());
    CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopCommonModes, ^{
      [host removeFromSuperview];
    });
    CFRunLoopWakeUp(CFRunLoopGetMain());
    return true;
  }
  // `window.close()`: the app decides, and closes the page itself if it agrees.
  [view_.events browserRequestsClose];
  return true;
}

bool Client::GetAuthCredentials(CefRefPtr<CefBrowser> browser,
                                const CefString& origin_url,
                                bool isProxy,
                                const CefString& host,
                                int port,
                                const CefString& realm,
                                const CefString& scheme,
                                CefRefPtr<CefAuthCallback> callback) {
  // Called on CEF's IO thread: the question goes to the main thread.
  __weak MCEFBrowserView* view = view_;
  NSString* hostName = String(host) ?: @"";
  NSString* realmName = String(realm);
  NSString* schemeName = String(scheme) ?: @"basic";
  dispatch_async(dispatch_get_main_queue(), ^{
    id<MCEFBrowserEvents> events = view.events;
    if (events == nil) {
      callback->Cancel();
      return;
    }
    [events browserNeedsCredentialForHost:hostName
                                     port:port
                                    realm:realmName
                                   scheme:schemeName
                                  isProxy:isProxy
                               completion:^(NSString* user, NSString* password) {
                                 if (user != nil) {
                                   callback->Continue(user.UTF8String, (password ?: @"").UTF8String);
                                 } else {
                                   callback->Cancel();
                                 }
                               }];
  });
  return true;
}

bool Client::OnCertificateError(CefRefPtr<CefBrowser> browser,
                                cef_errorcode_t cert_error,
                                const CefString& request_url,
                                CefRefPtr<CefSSLInfo> ssl_info,
                                CefRefPtr<CefCallback> callback) {
  id<MCEFBrowserEvents> events = view_.events;
  if (events == nil) {
    return false;
  }
  NSArray<NSData*>* chain = ssl_info ? CertificateChain(ssl_info->GetX509Certificate()) : @[];
  [events browserCertificateError:cert_error
                              url:String(request_url) ?: @""
                            chain:chain
                       completion:^(BOOL proceed) {
                         if (proceed) {
                           callback->Continue();
                         } else {
                           callback->Cancel();
                         }
                       }];
  return true;
}

void Client::OnRenderProcessTerminated(CefRefPtr<CefBrowser> browser,
                                       TerminationStatus status,
                                       int error_code,
                                       const CefString& error_string) {
  [view_.events browserProcessTerminated];
}

void Client::OnLoadError(CefRefPtr<CefBrowser> browser,
                         CefRefPtr<CefFrame> frame,
                         ErrorCode errorCode,
                         const CefString& errorText,
                         const CefString& failedUrl) {
  [view_.events browserLoadFailed:errorCode url:String(failedUrl) ?: @"" isMainFrame:frame->IsMain()];
}

}  // namespace mcef
