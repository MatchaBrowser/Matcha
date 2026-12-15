// CEF's side of a profile's data.
#pragma once

#import "CEFBridge.h"

#include "include/cef_request_context.h"
#include "include/cef_request_context_handler.h"

@interface MCEFContext (Context)
- (CefRefPtr<CefRequestContext>)context;
@end
