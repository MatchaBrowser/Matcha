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
  BrowserCreated(browser);
  // Released at the end of this call.
  MCEFBrowserView* view = awaited_view_;
  awaited_view_ = nil;
  if (closing_) {
    // Closed before CEF made the browser.
    browser->GetHost()->CloseBrowser(true);
    return;
  }
  devtools_registration_ = browser->GetHost()->AddDevToolsMessageObserver(this);
  [view ?: view_ browserWasCreated];
}

void Client::OnBeforeClose(CefRefPtr<CefBrowser> browser) {
  BrowserClosed(browser);
  browser_ = nullptr;
  devtools_registration_ = nullptr;
  auto calls = std::move(devtools_calls_);
  devtools_calls_.clear();
  for (auto& [id, call] : calls) {
    call.completion(nil);
  }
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

void Client::RunDevToolsMethod(NSString* method,
                               NSDictionary* parameters,
                               NSString* session,
                               void (^completion)(NSDictionary* result)) {
  const int id = next_devtools_id_++;
  NSMutableDictionary* message =
      [NSMutableDictionary dictionaryWithDictionary:@{@"id" : @(id), @"method" : method, @"params" : parameters ?: @{}}];
  if (session.length > 0) {
    message[@"sessionId"] = session;
  }
  NSData* json = browser_ && [NSJSONSerialization isValidJSONObject:message]
                     ? [NSJSONSerialization dataWithJSONObject:message options:0 error:nil]
                     : nil;
  if (json == nil) {
    completion(nil);
    return;
  }
  devtools_calls_[id] = {session.UTF8String ?: "", [completion copy]};
  if (!browser_->GetHost()->SendDevToolsMessage(json.bytes, json.length)) {
    devtools_calls_.erase(id);
    completion(nil);
  }
}

// Every answer and event of the protocol, the sessions of the frames in other processes included. They are delivered
// after this call, in order: CEF doesn't want a page to load from inside it.
bool Client::OnDevToolsMessage(CefRefPtr<CefBrowser> browser, const void* message, size_t message_size) {
  NSData* json = [NSData dataWithBytes:message length:message_size];
  NSDictionary* fields = [NSJSONSerialization JSONObjectWithData:json options:0 error:nil];
  if (![fields isKindOfClass:[NSDictionary class]]) {
    return true;
  }
  if (NSNumber* identifier = fields[@"id"]) {
    auto found = devtools_calls_.find(identifier.intValue);
    if (found != devtools_calls_.end()) {
      auto completion = found->second.completion;
      devtools_calls_.erase(found);
      NSDictionary* result = fields[@"error"] == nil ? fields[@"result"] ?: @{} : nil;
      dispatch_async(dispatch_get_main_queue(), ^{
        completion(result);
      });
    }
    return true;
  }
  NSString* method = fields[@"method"];
  NSDictionary* parameters = fields[@"params"] ?: @{};
  static NSSet<NSString*>* const handled =
      [NSSet setWithObjects:@"Runtime.bindingCalled", @"Target.attachedToTarget", @"Target.detachedFromTarget",
                            @"Page.frameNavigated", @"Page.documentOpened", @"Page.frameDetached",
                            @"Page.frameStoppedLoading", nil];
  if (![handled containsObject:method]) {
    return true;
  }
  if ([method isEqualToString:@"Target.detachedFromTarget"]) {
    // The frame is gone: what was asked of it never answers.
    const std::string gone = [parameters[@"sessionId"] UTF8String] ?: "";
    std::vector<void (^)(NSDictionary*)> completions;
    for (auto call = devtools_calls_.begin(); call != devtools_calls_.end();) {
      if (!gone.empty() && call->second.session == gone) {
        completions.push_back(call->second.completion);
        call = devtools_calls_.erase(call);
      } else {
        ++call;
      }
    }
    for (auto completion : completions) {
      dispatch_async(dispatch_get_main_queue(), ^{
        completion(nil);
      });
    }
  }
  __weak MCEFBrowserView* view = view_;
  NSData* values = [NSJSONSerialization dataWithJSONObject:parameters options:0 error:nil];
  NSString* session = fields[@"sessionId"] ?: @"";
  dispatch_async(dispatch_get_main_queue(), ^{
    [view.delegate browserDevToolsEvent:method parameters:values session:session];
  });
  return true;
}

}  // namespace mcef
