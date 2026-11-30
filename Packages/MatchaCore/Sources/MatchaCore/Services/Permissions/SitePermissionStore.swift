import Foundation
import Observation
import OSLog
import SwiftData

/// Permission decisions of a session (task 5.2): the in-memory table, observed by the site settings panel and by
/// Settings, and its `SitePermissionRecord` records. A private window has no context: its decisions live in memory for
/// the lifetime of the window, and nothing is written.
@MainActor
@Observable
public final class SitePermissionStore {
    public private(set) var table: SitePermissionTable
    /// What websites may do without asking (open another app, audit W2).
    public let actions: SiteActionAllowances
    /// Invalid certificates the user chose to accept, until the app quits (audit K5).
    public let certificateExceptions = CertificateExceptions()
    /// Store in which to remember the decisions; nil for a private window.
    @ObservationIgnored private let context: ModelContext?

    public init(context: ModelContext?, actions: SiteActionAllowances = SiteActionAllowances(defaults: nil)) {
        self.context = context
        self.actions = actions
        table = SitePermissionTable(Self.load(from: context))
    }

    /// True if the decisions are saved (false for a private window).
    public var isPersistent: Bool {
        context != nil
    }

    /// Remembered decisions, in the order of Settings.
    public var entries: [SitePermissionEntry] {
        table.sortedEntries
    }

    public func decisions(for origin: SiteOrigin, profileID: UUID?) -> [SitePermissionKind: SitePermissionDecision] {
        table.decisions(for: origin, profileID: profileID)
    }

    public func decision(_ kind: SitePermissionKind, for origin: SiteOrigin, profileID: UUID?) -> SitePermissionDecision? {
        decisions(for: origin, profileID: profileID)[kind]
    }

    /// Remembers `decision` (nil: forgets it, “Ask”).
    public func set(_ decision: SitePermissionDecision?, for kind: SitePermissionKind, origin: SiteOrigin, profileID: UUID?) {
        let date = Date.now
        table.set(decision, for: kind, origin: origin, profileID: profileID, date: date)
        let value = decision?.rawValue ?? "ask"
        Logger.permissions
            .info("\(kind.rawValue, privacy: .public): \(value, privacy: .public) for \(origin.displayHost, privacy: .private)")
        guard let context else {
            return
        }
        let records = matchingRecords(profileID: profileID, origin: origin, kind: kind, in: context)
        if let decision, let record = records.first {
            record.decisionValue = decision.rawValue
            record.date = date
            records.dropFirst().forEach(context.delete)
        } else {
            records.forEach(context.delete)
            if let decision {
                context.insert(SitePermissionRecord(
                    profileID: profileID,
                    originKey: origin.key,
                    kind: kind,
                    decision: decision,
                    date: date,
                ))
            }
        }
        save(context)
    }

    public func remove(_ entry: SitePermissionEntry) {
        set(nil, for: entry.kind, origin: entry.origin, profileID: entry.profileID)
    }

    /// Forgets the decisions of a deleted profile, and what it allowed websites to do.
    public func removeAll(profileID: UUID) {
        table.removeAll(profileID: profileID)
        actions.removeAll(profileID: profileID)
        guard let context else {
            return
        }
        Self.records(in: context).filter { $0.profileID == profileID }.forEach(context.delete)
        save(context)
    }

    private func matchingRecords(
        profileID: UUID?,
        origin: SiteOrigin,
        kind: SitePermissionKind,
        in context: ModelContext,
    ) -> [SitePermissionRecord] {
        // Few decisions: an in-memory filter is enough and avoids a predicate on an optional identifier.
        let sorted = FetchDescriptor<SitePermissionRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        return Self.records(in: context, sorted)
            .filter { $0.profileID == profileID && $0.originKey == origin.key && $0.kindValue == kind.rawValue }
    }

    /// The saved records; none after a read failure, which is logged rather than taken for an absence (review TR4).
    private static func records(
        in context: ModelContext,
        _ descriptor: FetchDescriptor<SitePermissionRecord> = FetchDescriptor(),
    ) -> [SitePermissionRecord] {
        do {
            return try context.fetch(descriptor)
        } catch {
            Logger.permissions.error("Saved decisions unreadable: \(error.logSummary, privacy: .public)")
            return []
        }
    }

    private func save(_ context: ModelContext) {
        do {
            try context.save()
        } catch {
            Logger.permissions.error("Decision not saved: \(error.logSummary, privacy: .public)")
        }
    }

    /// Readable records; an unknown origin, permission or decision is ignored.
    private static func load(from context: ModelContext?) -> [SitePermissionEntry] {
        guard let context else {
            return []
        }
        return records(in: context).compactMap { record in
            guard let origin = SiteOrigin(key: record.originKey),
                  let kind = SitePermissionKind(rawValue: record.kindValue),
                  let decision = SitePermissionDecision(rawValue: record.decisionValue)
            else {
                Logger.permissions.notice("Unreadable saved decision, ignored")
                return nil
            }
            return SitePermissionEntry(
                key: .init(profileID: record.profileID, origin: origin, kind: kind),
                decision: decision,
                date: record.date,
            )
        }
    }
}
