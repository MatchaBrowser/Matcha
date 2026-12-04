#import "CEFBridge.h"

@implementation MCEFFrameInfo

- (instancetype)initWithMain:(BOOL)isMainFrame url:(NSString*)url identifier:(NSString*)identifier {
  self = [super init];
  if (self) {
    _isMainFrame = isMainFrame;
    _url = [url copy];
    _identifier = [identifier copy];
  }
  return self;
}

@end

@implementation MCEFNavigationRequest

- (instancetype)initWithURL:(NSString*)url
                      frame:(MCEFFrameInfo*)frame
                 transition:(MCEFTransition)transition
                  modifiers:(MCEFModifiers)modifiers
                userGesture:(BOOL)userGesture
                      width:(double)width
                     height:(double)height {
  self = [super init];
  if (self) {
    _url = [url copy];
    _frame = frame;
    _transition = transition;
    _modifiers = modifiers;
    _userGesture = userGesture;
    _width = width;
    _height = height;
  }
  return self;
}

@end

@implementation MCEFDownloadItem

- (instancetype)initWithIdentifier:(uint32_t)identifier
                               url:(NSString*)url
                          mimeType:(NSString*)mimeType
                     suggestedName:(NSString*)suggestedName
                          received:(int64_t)received
                             total:(int64_t)total
                          complete:(BOOL)complete
                          canceled:(BOOL)canceled
                       interrupted:(BOOL)interrupted {
  self = [super init];
  if (self) {
    _identifier = identifier;
    _url = [url copy];
    _mimeType = [mimeType copy];
    _suggestedName = [suggestedName copy];
    _receivedBytes = received;
    _totalBytes = total;
    _isComplete = complete;
    _isCanceled = canceled;
    _isInterrupted = interrupted;
  }
  return self;
}

@end
