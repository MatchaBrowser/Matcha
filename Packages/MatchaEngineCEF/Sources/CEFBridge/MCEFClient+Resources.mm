// The files of a page of the app's own: every request of the page is answered by the app, never by the network.
#include "MCEFClient.h"

#include <algorithm>
#include <cstring>

#include "include/cef_resource_handler.h"
#include "include/cef_resource_request_handler.h"

namespace mcef {
namespace {

class AppResource : public CefResourceHandler {
 public:
  explicit AppResource(MCEFResource* (^provider)(NSString* url)) : provider_(provider) {}

  // The app answers on the main thread.
  bool Open(CefRefPtr<CefRequest> request, bool& handle_request, CefRefPtr<CefCallback> callback) override {
    handle_request = false;
    NSString* url = String(request->GetURL()) ?: @"";
    CefRefPtr<AppResource> self(this);
    dispatch_async(dispatch_get_main_queue(), ^{
      self->resource_ = self->provider_(url);
      if (self->resource_ != nil) {
        callback->Continue();
      } else {
        callback->Cancel();
      }
    });
    return true;
  }

  void GetResponseHeaders(CefRefPtr<CefResponse> response, int64_t& response_length, CefString& redirect_url) override {
    response->SetStatus(200);
    CefResponse::HeaderMap headers;
    for (NSString* name in resource_.headers) {
      NSString* value = resource_.headers[name];
      headers.emplace(name.UTF8String, value.UTF8String);
      if ([name caseInsensitiveCompare:@"Content-Type"] == NSOrderedSame) {
        NSString* type = [value componentsSeparatedByString:@";"].firstObject;
        response->SetMimeType([type stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet].UTF8String);
      }
    }
    response->SetHeaderMap(headers);
    response_length = static_cast<int64_t>(resource_.data.length);
  }

  bool Read(void* data_out, int bytes_to_read, int& bytes_read, CefRefPtr<CefResourceReadCallback> callback) override {
    const size_t left = resource_.data.length - offset_;
    const size_t count = std::min(left, static_cast<size_t>(bytes_to_read));
    if (count > 0) {
      std::memcpy(data_out, static_cast<const char*>(resource_.data.bytes) + offset_, count);
    }
    offset_ += count;
    bytes_read = static_cast<int>(count);
    return count > 0;
  }

  void Cancel() override {}

 private:
  MCEFResource* (^provider_)(NSString* url);
  MCEFResource* resource_ = nil;
  size_t offset_ = 0;

  IMPLEMENT_REFCOUNTING(AppResource);
};

class AppResources : public CefResourceRequestHandler {
 public:
  explicit AppResources(MCEFResource* (^provider)(NSString* url)) : provider_(provider) {}

  CefRefPtr<CefResourceHandler> GetResourceHandler(CefRefPtr<CefBrowser> browser,
                                                   CefRefPtr<CefFrame> frame,
                                                   CefRefPtr<CefRequest> request) override {
    return new AppResource(provider_);
  }

 private:
  MCEFResource* (^provider_)(NSString* url);

  IMPLEMENT_REFCOUNTING(AppResources);
};

}  // namespace

CefRefPtr<CefResourceRequestHandler> Client::GetResourceRequestHandler(CefRefPtr<CefBrowser> browser,
                                                                       CefRefPtr<CefFrame> frame,
                                                                       CefRefPtr<CefRequest> request,
                                                                       bool is_navigation,
                                                                       bool is_download,
                                                                       const CefString& request_initiator,
                                                                       bool& disable_default_handling) {
  if (resource_provider_ == nil) {
    // The main document is the user's choice, or the page's: never an ad.
    const bool is_main_document = is_navigation && frame != nullptr && frame->IsMain();
    return is_main_document || is_download || request_filter() == nil ? nullptr : MakeRequestFilter(this);
  }
  disable_default_handling = true;
  return new AppResources(resource_provider_);
}

}  // namespace mcef
