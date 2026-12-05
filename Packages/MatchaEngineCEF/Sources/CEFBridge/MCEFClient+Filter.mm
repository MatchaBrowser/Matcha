// The blocker: each request of a page is asked to the app before it leaves (task 15.7), on CEF's IO thread.
#include "MCEFClient.h"

#include "include/cef_resource_request_handler.h"

namespace mcef {
namespace {

NSString* Kind(cef_resource_type_t type) {
  switch (type) {
    case RT_MAIN_FRAME:
    case RT_SUB_FRAME:
      return @"document";
    case RT_STYLESHEET:
      return @"style-sheet";
    case RT_SCRIPT:
    case RT_WORKER:
    case RT_SHARED_WORKER:
    case RT_SERVICE_WORKER:
      return @"script";
    case RT_IMAGE:
    case RT_FAVICON:
      return @"image";
    case RT_FONT_RESOURCE:
      return @"font";
    case RT_MEDIA:
      return @"media";
    case RT_XHR:
      return @"fetch";
    case RT_PING:
      return @"ping";
    default:
      return @"other";
  }
}

class RequestFilter : public CefResourceRequestHandler {
 public:
  explicit RequestFilter(CefRefPtr<Client> client) : client_(client) {}

  ReturnValue OnBeforeResourceLoad(CefRefPtr<CefBrowser> browser,
                                   CefRefPtr<CefFrame> frame,
                                   CefRefPtr<CefRequest> request,
                                   CefRefPtr<CefCallback> callback) override {
    @autoreleasepool {
      MCEFRequestFilter filter = client_->request_filter();
      NSString* url = String(request->GetURL());
      if (filter == nil || !([url hasPrefix:@"http:"] || [url hasPrefix:@"https:"])) {
        return RV_CONTINUE;
      }
      // Empty in a frame of another site: the page's address then.
      NSString* document = String(request->GetFirstPartyForCookies());
      if (document == nil && browser != nullptr) {
        CefRefPtr<CefFrame> main = browser->GetMainFrame();
        document = main != nullptr ? String(main->GetURL()) : nil;
      }
      const BOOL in_main_frame = frame == nullptr || frame->IsMain();
      MCEFRequest* asked = [[MCEFRequest alloc] initWithURL:url
                                                documentURL:document ?: @""
                                                       kind:Kind(request->GetResourceType())
                                                inMainFrame:in_main_frame];
      return filter(asked) ? RV_CANCEL : RV_CONTINUE;
    }
  }

 private:
  CefRefPtr<Client> client_;

  IMPLEMENT_REFCOUNTING(RequestFilter);
};

}  // namespace

CefRefPtr<CefResourceRequestHandler> MakeRequestFilter(CefRefPtr<Client> client) {
  return new RequestFilter(client);
}

void Client::SetRequestFilter(MCEFRequestFilter filter) {
  std::lock_guard<std::mutex> lock(filter_lock_);
  request_filter_ = [filter copy];
}

MCEFRequestFilter Client::request_filter() {
  std::lock_guard<std::mutex> lock(filter_lock_);
  return request_filter_;
}

}  // namespace mcef
