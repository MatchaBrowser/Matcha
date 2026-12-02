// The page's dialogs, file choosers and permission requests, handed to the view's events.
#include "MCEFClient.h"

namespace mcef {

bool Client::OnJSDialog(CefRefPtr<CefBrowser> browser,
                        const CefString& origin_url,
                        JSDialogType dialog_type,
                        const CefString& message_text,
                        const CefString& default_prompt_text,
                        CefRefPtr<CefJSDialogCallback> callback,
                        bool& suppress_message) {
  id<MCEFBrowserEvents> events = view_.events;
  if (events == nil) {
    suppress_message = true;
    return false;
  }
  [events browserShowsDialog:dialog_type
                     message:String(message_text) ?: @""
                 defaultText:String(default_prompt_text) ?: @""
                      origin:String(origin_url)
                  completion:^(BOOL confirmed, NSString* text) {
                    callback->Continue(confirmed, (text ?: @"").UTF8String);
                  }];
  return true;
}

// Leaving a page is never held back by it.
bool Client::OnBeforeUnloadDialog(CefRefPtr<CefBrowser> browser,
                                  const CefString& message_text,
                                  bool is_reload,
                                  CefRefPtr<CefJSDialogCallback> callback) {
  callback->Continue(true, CefString());
  return true;
}

bool Client::OnFileDialog(CefRefPtr<CefBrowser> browser,
                          FileDialogMode mode,
                          const CefString& title,
                          const CefString& default_file_path,
                          const std::vector<CefString>& accept_filters,
                          const std::vector<CefString>& accept_extensions,
                          const std::vector<CefString>& accept_descriptions,
                          CefRefPtr<CefFileDialogCallback> callback) {
  id<MCEFBrowserEvents> events = view_.events;
  // Saving (`showSaveFilePicker`) keeps CEF's own panel.
  if (events == nil || mode == FILE_DIALOG_SAVE) {
    return false;
  }
  [events browserChoosesFilesMultiple:mode == FILE_DIALOG_OPEN_MULTIPLE
                          directories:mode == FILE_DIALOG_OPEN_FOLDER
                           completion:^(NSArray<NSString*>* paths) {
                             if (paths == nil) {
                               callback->Cancel();
                               return;
                             }
                             std::vector<CefString> files;
                             for (NSString* path in paths) {
                               files.push_back(path.UTF8String);
                             }
                             callback->Continue(files);
                           }];
  return true;
}

bool Client::OnRequestMediaAccessPermission(CefRefPtr<CefBrowser> browser,
                                            CefRefPtr<CefFrame> frame,
                                            const CefString& requesting_origin,
                                            uint32_t requested_permissions,
                                            CefRefPtr<CefMediaAccessCallback> callback) {
  const uint32_t devices = CEF_MEDIA_PERMISSION_DEVICE_AUDIO_CAPTURE | CEF_MEDIA_PERMISSION_DEVICE_VIDEO_CAPTURE;
  const uint32_t asked = requested_permissions & devices;
  id<MCEFBrowserEvents> events = view_.events;
  // Sharing the screen isn't offered (yet): refused, as everything when no one answers.
  if (events == nil || asked == 0 || (requested_permissions & ~devices) != 0) {
    callback->Cancel();
    return true;
  }
  [events browserRequestsCamera:(asked & CEF_MEDIA_PERMISSION_DEVICE_VIDEO_CAPTURE) != 0
                     microphone:(asked & CEF_MEDIA_PERMISSION_DEVICE_AUDIO_CAPTURE) != 0
                          frame:FrameInfo(frame)
                     completion:^(BOOL allowed) {
                       if (allowed) {
                         callback->Continue(asked);
                       } else {
                         callback->Cancel();
                       }
                     }];
  return true;
}

// Other permissions (notifications, location…) aren't offered by Chromium itself: the app's own scripts do it.
bool Client::OnShowPermissionPrompt(CefRefPtr<CefBrowser> browser,
                                    uint64_t prompt_id,
                                    const CefString& requesting_origin,
                                    uint32_t requested_permissions,
                                    CefRefPtr<CefPermissionPromptCallback> callback) {
  callback->Continue(CEF_PERMISSION_RESULT_DENY);
  return true;
}

}  // namespace mcef
