// CEF's work on the app's own run loop (SwiftUI's): CEF asks for it (OnScheduleMessagePumpWork) and the pump does it
// on the main thread, at once or after a delay, and at least 30 times a second while CEF runs.
#pragma once

#include <cstdint>

namespace mcef {

/// From any thread.
void ScheduleWork(int64_t delay_ms);
/// CEF's work is running: the caller is called by CEF.
bool IsWorking();
/// The pump stops: no more work is done (before CefShutdown).
void StopPump();

}  // namespace mcef
