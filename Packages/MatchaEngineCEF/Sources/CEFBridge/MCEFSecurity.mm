#import "CEFBridge.h"

@implementation MCEFSecurity

- (instancetype)initWithSecure:(BOOL)secure insecureContent:(BOOL)insecure chain:(NSArray<NSData*>*)chain {
  self = [super init];
  if (self) {
    _isSecureConnection = secure;
    _hasInsecureContent = insecure;
    _certificateChain = [chain copy];
  }
  return self;
}

@end
