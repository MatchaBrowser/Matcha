#include "MCEFMessagePump.h"

#import <Foundation/Foundation.h>

#include <algorithm>

#include "include/cef_app.h"

namespace mcef {
namespace {

// At most this long between two rounds of work, as CEF's own samples do with an external pump.
constexpr int64_t kMaxDelayMs = 1000 / 30;

NSTimer* timer = nil;
bool working = false;
bool asked_while_working = false;
bool stopped = false;

void ScheduleOnMain(int64_t delay_ms);

void DoWork() {
  if (stopped) {
    return;
  }
  if (working) {
    asked_while_working = true;
    return;
  }
  working = true;
  CefDoMessageLoopWork();
  working = false;
  if (asked_while_working) {
    asked_while_working = false;
    ScheduleOnMain(0);
  } else if (timer == nil) {
    ScheduleOnMain(kMaxDelayMs);
  }
}

void ScheduleOnMain(int64_t delay_ms) {
  [timer invalidate];
  timer = nil;
  if (stopped) {
    return;
  }
  const NSTimeInterval interval = static_cast<double>(std::clamp<int64_t>(delay_ms, 0, kMaxDelayMs)) / 1000;
  // A timer even for "at once": work never runs inside the caller (CEF itself, sometimes), and runs during a menu or a
  // window resize too (common modes).
  timer = [NSTimer timerWithTimeInterval:interval
                                 repeats:NO
                                   block:^(NSTimer*) {
                                     timer = nil;
                                     DoWork();
                                   }];
  [[NSRunLoop mainRunLoop] addTimer:timer forMode:NSRunLoopCommonModes];
}

}  // namespace

void ScheduleWork(int64_t delay_ms) {
  if ([NSThread isMainThread]) {
    ScheduleOnMain(delay_ms);
  } else {
    dispatch_async(dispatch_get_main_queue(), ^{
      ScheduleOnMain(delay_ms);
    });
  }
}

bool IsWorking() {
  return working;
}

void StopPump() {
  stopped = true;
  [timer invalidate];
  timer = nil;
}

}  // namespace mcef
