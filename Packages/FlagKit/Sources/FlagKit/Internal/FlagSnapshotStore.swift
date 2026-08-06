//
//  FlagSnapshotStore.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import os

/// In-memory, synchronously-readable snapshot of the currently active flags.
///
/// Public flag reads (``FlagKit/isEnabled(_:default:)`` etc.) are synchronous, so
/// they cannot hop onto an actor. This store backs those reads with a lock-guarded
/// dictionary — the same pattern LaunchDarkly/Statsig-style SDKs use: async
/// coordination updates the snapshot, sync reads observe it.
///
/// It stores the rich ``FlagRecord`` (value + rollout + targeting) so the evaluation
/// engine can consult rollout/targeting on the synchronous read path, and projects
/// down to ``FeatureFlag`` for the public value accessors.
final class FlagSnapshotStore: Sendable {

    private let state = OSAllocatedUnfairLock<[String: FlagRecord]>(initialState: [:])

    // MARK: Record access (evaluation path)

    func record(for key: String) -> FlagRecord? {
        state.withLock { $0[key] }
    }

    func allRecords() -> [FlagRecord] {
        state.withLock { Array($0.values) }
    }

    // MARK: Flag access (public projection)

    func flag(for key: String) -> FeatureFlag? {
        state.withLock { $0[key]?.flag }
    }

    func allFlags() -> [FeatureFlag] {
        state.withLock { $0.values.map(\.flag) }
    }

    var count: Int {
        state.withLock { $0.count }
    }

    // MARK: Typed accessors

    func boolValue(for key: String) -> Bool? {
        guard let raw = record(for: key)?.value else { return nil }
        return Self.parseBool(raw)
    }

    func stringValue(for key: String) -> String? {
        record(for: key)?.value
    }

    func intValue(for key: String) -> Int? {
        guard let raw = record(for: key)?.value else { return nil }
        return Int(raw)
    }

    func doubleValue(for key: String) -> Double? {
        guard let raw = record(for: key)?.value else { return nil }
        return Double(raw)
    }

    // MARK: Writes

    func replaceRecords(_ records: [FlagRecord]) {
        let mapped = Dictionary(records.map { ($0.key, $0) }, uniquingKeysWith: { _, new in new })
        state.withLock { $0 = mapped }
    }

    func upsertRecord(_ record: FlagRecord) {
        state.withLock { $0[record.key] = record }
    }

    /// Convenience for callers that only have base flags (no rollout/targeting).
    func replaceAll(with flags: [FeatureFlag]) {
        replaceRecords(flags.map { FlagRecord(flag: $0) })
    }

    func upsert(_ flag: FeatureFlag) {
        upsertRecord(FlagRecord(flag: flag))
    }

    func clear() {
        state.withLock { $0.removeAll() }
    }

    // MARK: Parsing helpers

    static func parseBool(_ raw: String) -> Bool? {
        switch raw.lowercased() {
        case "true", "1", "yes", "on": return true
        case "false", "0", "no", "off": return false
        default: return nil
        }
    }
}
