// Downloads: where to write them comes from the app (the downloads list), their progress goes back to it.
#include "MCEFClient.h"

namespace mcef {
namespace {

MCEFDownloadItem* Item(CefRefPtr<CefDownloadItem> item, const CefString& suggested_name) {
  return [[MCEFDownloadItem alloc] initWithIdentifier:item->GetId()
                                                  url:String(item->GetURL()) ?: @""
                                             mimeType:String(item->GetMimeType())
                                        suggestedName:String(suggested_name) ?: String(item->GetSuggestedFileName()) ?: @""
                                             received:item->GetReceivedBytes()
                                                total:item->GetTotalBytes() > 0 ? item->GetTotalBytes() : -1
                                             complete:item->IsComplete()
                                             canceled:item->IsCanceled()
                                          interrupted:item->IsInterrupted()];
}

}  // namespace

bool Client::CanDownload(CefRefPtr<CefBrowser> browser, const CefString& url, const CefString& request_method) {
  return view_.events != nil;
}

bool Client::OnBeforeDownload(CefRefPtr<CefBrowser> browser,
                              CefRefPtr<CefDownloadItem> download_item,
                              const CefString& suggested_name,
                              CefRefPtr<CefBeforeDownloadCallback> callback) {
  id<MCEFBrowserEvents> events = view_.events;
  if (events == nil) {
    return false;
  }
  const std::string url = download_item->GetURL().ToString();
  const bool approved = approved_downloads_.erase(url) > 0;
  const uint32_t identifier = download_item->GetId();
  CefRefPtr<Client> self(this);
  [events browserDownloadWillStart:Item(download_item, suggested_name)
                          approved:approved
                        completion:^(NSString* path) {
                          if (path != nil) {
                            callback->Continue(path.UTF8String, false);
                          } else {
                            // Never continued: CEF drops it; an update that comes anyway cancels it.
                            self->canceled_downloads_.insert(identifier);
                          }
                        }];
  return true;
}

void Client::OnDownloadUpdated(CefRefPtr<CefBrowser> browser,
                               CefRefPtr<CefDownloadItem> download_item,
                               CefRefPtr<CefDownloadItemCallback> callback) {
  const uint32_t identifier = download_item->GetId();
  if (canceled_downloads_.count(identifier) > 0 && download_item->IsInProgress()) {
    callback->Cancel();
    return;
  }
  const bool ended = download_item->IsComplete() || download_item->IsCanceled() || download_item->IsInterrupted();
  if (ended) {
    download_callbacks_.erase(identifier);
    canceled_downloads_.erase(identifier);
  } else {
    download_callbacks_[identifier] = callback;
  }
  [view_.events browserDownloadDidUpdate:Item(download_item, CefString())];
}

void Client::StartDownload(const std::string& url) {
  if (browser_) {
    approved_downloads_.insert(url);
    browser_->GetHost()->StartDownload(url);
  }
}

void Client::CancelDownload(uint32_t identifier) {
  auto found = download_callbacks_.find(identifier);
  if (found != download_callbacks_.end()) {
    found->second->Cancel();
  } else {
    canceled_downloads_.insert(identifier);
  }
}

}  // namespace mcef
