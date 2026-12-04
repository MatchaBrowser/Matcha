import AppKit
import CEFBridge
import Foundation
import MatchaEngineCEF
import Testing

/// The tests run while the app does, then it quits with their result (scripts/test-cef.sh).
let application = MatchaCEFApplication.shared
application.setActivationPolicy(.accessory)
CEFTestEngine.startEngine()
Task { @MainActor in
    await CEFTestEngine.startSite()
    let status: CInt = await Testing.__swiftPMEntryPoint()
    CEFTestEngine.status = status
    // Its own quitting too: CEF shuts down with every page closed.
    atexit { _exit(CEFTestEngine.status) }
    application.terminate(nil)
}

application.run()
