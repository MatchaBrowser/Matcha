#include "MCEFContext.h"

@implementation MCEFContext {
  CefRefPtr<CefRequestContext> _context;
}

+ (NSHashTable<MCEFContext*>*)contexts {
  static NSHashTable<MCEFContext*>* const contexts = [NSHashTable weakObjectsHashTable];
  return contexts;
}

- (instancetype)initWithCachePath:(NSString*)cachePath {
  self = [super init];
  if (self && MCEFRuntime.isRunning) {
    CefRequestContextSettings settings;
    if (cachePath != nil) {
      CefString(&settings.cache_path) = cachePath.UTF8String;
    }
    _context = CefRequestContext::CreateContext(settings, nullptr);
    [MCEFContext.contexts addObject:self];
  }
  return self;
}

- (CefRefPtr<CefRequestContext>)context {
  return _context;
}

+ (void)releaseAll {
  for (MCEFContext* context in self.contexts.allObjects) {
    context->_context = nullptr;
  }
}

@end
