import Foundation
import OSLog

/// Fills a frame of a page with a login of the vault (`VAULT.md` § 8.3): only the frame named, through the vault's
/// own content world, and only if the frame is still at the origin Matcha checked.
@MainActor
public enum VaultFiller {
    /// Fills `username` and `password` in `frame`; false if nothing was filled (the frame changed, no field).
    public static func fill(
        _ frame: VaultPageForms.Frame, in page: any PageScriptRunning, username: String,
        password: String,
    ) async -> Bool {
        await call(
            VaultFillScript.fillBody,
            arguments: ["username": username, "password": password, "expected": frame.origin],
            in: frame,
            page: page,
        )
    }

    /// Fills a new password in the sign-up or change of password form of `frame`.
    public static func fillNewPassword(_ password: String, in frame: VaultPageForms.Frame, page: any PageScriptRunning) async -> Bool {
        await call(VaultFillScript.fillNewBody, arguments: ["password": password, "expected": frame.origin], in: frame, page: page)
    }

    /// Fills a one-time code in `frame`.
    public static func fillCode(_ code: String, in frame: VaultPageForms.Frame, page: any PageScriptRunning) async -> Bool {
        await call(VaultFillScript.fillCodeBody, arguments: ["code": code, "expected": frame.origin], in: frame, page: page)
    }

    private static func call(
        _ body: String,
        arguments: [String: Any],
        in frame: VaultPageForms.Frame,
        page: any PageScriptRunning,
    ) async -> Bool {
        do {
            let result = try await page.callScript(body, arguments: arguments, in: frame.frame, world: VaultFillScript.world)
            return result as? Bool ?? false
        } catch {
            Logger.vault.notice("Fill not done: \(error.logSummary, privacy: .public)")
            return false
        }
    }
}
