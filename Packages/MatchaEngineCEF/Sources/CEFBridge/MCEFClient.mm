#include "MCEFClient.h"

#include "MCEFBrowsers.h"

namespace mcef {

NSString* String(const CefString& value) {
  return value.empty() ? nil : [NSString stringWithUTF8String:value.ToString().c_str()];
}

MCEFFrameInfo* FrameInfo(CefRefPtr<CefFrame> frame) {
  if (!frame) {
    return [[MCEFFrameInfo alloc] initWithMain:YES url:nil identifier:@""];
  }
  return [[MCEFFrameInfo alloc] initWithMain:frame->IsMain()
                                         url:String(frame->GetURL())
                                  identifier:String(frame->GetIdentifier()) ?: @""];
}

NSArray<NSData*>* CertificateChain(CefRefPtr<CefX509Certificate> certificate) {
  NSMutableArray<NSData*>* chain = [NSMutableArray array];
  if (!certificate) {
    return chain;
  }
  auto append = [&](CefRefPtr<CefBinaryValue> der) {
    if (der && der->GetSize() > 0) {
      NSMutableData* data = [NSMutableData dataWithLength:der->GetSize()];
      der->GetData(data.mutableBytes, der->GetSize(), 0);
      [chain addObject:data];
    }
  };
  append(certificate->GetDEREncoded());
  CefX509Certificate::IssuerChainBinaryList issuers;
  certificate->GetDEREncodedIssuerChain(issuers);
  for (const auto& issuer : issuers) {
    append(issuer);
  }
  return chain;
}

Client::Client(MCEFBrowserView* view) : view_(view) {}

void Client::OnAfterCreated(CefRefPtr<CefBrowser> browser) {
  browser_ = browser;
  devtools_registration_ = browser->GetHost()->AddDevToolsMessageObserver(this);
  BrowserCreated(browser);
  [view_ browserWasCreated];
}

void Client::OnBeforeClose(CefRefPtr<CefBrowser> browser) {
  BrowserClosed(browser);
  browser_ = nullptr;
  devtools_registration_ = nullptr;
  for (auto& [id, completion] : devtools_completions_) {
    completion(nil);
  }
  devtools_completions_.clear();
  download_callbacks_.clear();
  if (find_completion_ != nil) {
    find_completion_(0);
    find_completion_ = nil;
  }
}

void Client::OnAddressChange(CefRefPtr<CefBrowser> browser, CefRefPtr<CefFrame> frame, const CefString& url) {
  if (frame->IsMain()) {
    [view_.delegate browserAddressDidChange:String(url)];
  }
}

void Client::OnTitleChange(CefRefPtr<CefBrowser> browser, const CefString& title) {
  [view_.delegate browserTitleDidChange:String(title)];
}

void Client::OnLoadingProgressChange(CefRefPtr<CefBrowser> browser, double progress) {
  [view_.delegate browserProgressDidChange:progress];
}

void Client::OnLoadingStateChange(CefRefPtr<CefBrowser> browser, bool isLoading, bool canGoBack, bool canGoForward) {
  [view_.delegate browserLoadingDidChange:isLoading canGoBack:canGoBack canGoForward:canGoForward];
}

void Client::OnLoadStart(CefRefPtr<CefBrowser> browser, CefRefPtr<CefFrame> frame, TransitionType transition_type) {
  if (frame->IsMain()) {
    [view_.delegate browserDidCommit:String(frame->GetURL()) ?: @""];
  }
}

void Client::OnMediaAccessChange(CefRefPtr<CefBrowser> browser, bool has_video_access, bool has_audio_access) {
  [view_.delegate browserMediaAccessDidChange:has_video_access || has_audio_access];
}

void Client::Find(const std::string& text, bool backwards, void (^completion)(int matches)) {
  if (!browser_) {
    completion(0);
    return;
  }
  if (find_completion_ != nil) {
    find_completion_(0);
  }
  find_completion_ = completion;
  const bool next = text == find_text_;
  find_text_ = text;
  browser_->GetHost()->Find(text, !backwards, false, next);
}

void Client::StopFinding() {
  find_text_.clear();
  if (find_completion_ != nil) {
    find_completion_(0);
    find_completion_ = nil;
  }
  if (browser_) {
    browser_->GetHost()->StopFinding(true);
  }
}

void Client::OnFindResult(CefRefPtr<CefBrowser> browser,
                          int identifier,
                          int count,
                          const CefRect& selectionRect,
                          int activeMatchOrdinal,
                          bool finalUpdate) {
  if (finalUpdate && find_completion_ != nil) {
    auto completion = find_completion_;
    find_completion_ = nil;
    completion(count);
  }
}

void Client::RunDevToolsMethod(const std::string& method,
                               CefRefPtr<CefDictionaryValue> parameters,
                               void (^completion)(NSData* result)) {
  if (!browser_) {
    completion(nil);
    return;
  }
  const int id = next_devtools_id_++;
  devtools_completions_[id] = completion;
  if (browser_->GetHost()->ExecuteDevToolsMethod(id, method, parameters) == 0) {
    devtools_completions_.erase(id);
    completion(nil);
  }
}

void Client::OnDevToolsMethodResult(CefRefPtr<CefBrowser> browser,
                                    int message_id,
                                    bool success,
                                    const void* result,
                                    size_t result_size) {
  auto found = devtools_completions_.find(message_id);
  if (found == devtools_completions_.end()) {
    return;
  }
  auto completion = found->second;
  devtools_completions_.erase(found);
  completion(success ? [NSData dataWithBytes:result length:result_size] : nil);
}

}  // namespace mcef
