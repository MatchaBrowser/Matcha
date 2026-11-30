import Foundation
import Observation

/// Sound of a page (tab, Peek, mini window, sign-in window; task 5.10): receives the messages of its script
/// (`PageAudioMessageHandler`) and drives the speaker icon of the sidebar (`isPlaying`), following the rules of
/// `PageAudioState`. Only a page placed in the sidebar shows the icon; Peek opened as a tab keeps its state.
@MainActor
@Observable
public final class PageAudio {
    /// True while the page plays a sound, and for `silenceDelay` afterwards.
    public private(set) var isPlaying = false
    @ObservationIgnored private var state = PageAudioState()
    /// Scheduled switch-off of the icon.
    @ObservationIgnored private var expiry: Task<Void, Never>?
    /// Wait until the switch-off; replaced in tests, which then decide when the delay has passed (review TS16).
    @ObservationIgnored public var sleep: @MainActor (Duration) async throws -> Void = { try await Task.sleep(for: $0) }

    /// True while the switch-off of the icon is scheduled (tests).
    public var isSwitchOffScheduled: Bool {
        expiry != nil
    }

    /// Delay between the end of the last sound and the switch-off of the icon (2 s); changed in tests.
    public var silenceDelay: TimeInterval {
        get { state.silenceDelay }
        set { state.silenceDelay = newValue }
    }

    public func receive(_ report: PageAudioReport) {
        state.apply(report, at: .now)
        publish()
    }

    /// All of the page's sound has just been paused, or the page changed (navigation, sleep, process termination, web
    /// view released): the icon switches off right away. If the page plays a sound again, its script says so again.
    public func reset() {
        state.reset()
        publish()
    }

    /// Copies the state and schedules the switch-off of the icon. Writing the same value notifies no one (Observation
    /// compares `Equatable` values, review CO8).
    private func publish() {
        isPlaying = state.isPlaying
        expiry?.cancel()
        expiry = nil
        guard let deadline = state.silenceDeadline else {
            return
        }
        let delay = max(0, deadline.timeIntervalSinceNow)
        let sleep = sleep
        expiry = Task { [weak self] in
            try? await sleep(.seconds(delay))
            guard !Task.isCancelled, let self else {
                return
            }
            expiry = nil
            // Same deadline (otherwise this task would have been cancelled): the clock never misses it by a hair.
            state.expire(at: max(.now, deadline))
            publish()
        }
    }
}
