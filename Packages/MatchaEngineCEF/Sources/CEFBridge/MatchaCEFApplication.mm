#import "CEFBridge.h"

#include "MCEFMessagePump.h"
#include "include/cef_application_mac.h"

@interface MatchaCEFApplication () <CefAppProtocol>
@end

@implementation MatchaCEFApplication {
  BOOL _handlingSendEvent;
}

- (BOOL)isHandlingSendEvent {
  return _handlingSendEvent;
}

- (void)setHandlingSendEvent:(BOOL)handlingSendEvent {
  _handlingSendEvent = handlingSendEvent;
}

// ⌘Q and the Quit menu wait for the end of what asks for them, for closing the pages needs both:
// - an event: AppKit keeps the page's view until then, and CEF waits for its end;
// - CEF's work: a page with the keyboard gets ⌘Q first, then CEF gives it to the menu, and can't work inside that call.
- (void)terminate:(id)sender {
  if (_handlingSendEvent || mcef::IsWorking()) {
    [self performSelector:@selector(terminateNow:) withObject:sender afterDelay:0];
  } else {
    [super terminate:sender];
  }
}

- (void)terminateNow:(id)sender {
  [super terminate:sender];
}

- (void)sendEvent:(NSEvent*)event {
  CefScopedSendingEvent sendingEventScoper;
  [super sendEvent:event];
}

@end
