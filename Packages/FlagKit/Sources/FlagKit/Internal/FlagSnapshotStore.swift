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
/// In Phase 1 the snapshot starts empty, so every typed getter falls through to the
/// caller's default. Later phases populate it from cache and remote.
final class FlagSnapshotStore: Sendable {

    private let state = OSAllocatedUnfairLock<[String: FeatureFlag]>(initialState: [:])

    // MARK: Reads

    func flag(for key: String) -> FeatureFlag? {
        state.withLock { $0[key] }
    }

    func allFlags() -> [FeatureFlag] {
        state.withLock { Array($0.values) }
    }

    var count: Int {
        state.withLock { $0.count }
    }

    // MARK: Typed accessors

    func boolValue(for key: String) -> Bool? {
        guard let raw = flag(for: key)?.value else { return nil }
        return Self.parseBool(raw)
    }

    func stringValue(for key: String) -> String? {
        flag(for: key)?.value
    }

    func intValue(for key: String) -> Int? {
        guard let raw = flag(for: key)?.value else { return nil }
        return Int(raw)
    }

    func doubleValue(for key: String) -> Double? {
        guard let raw = flag(for: key)?.value else { return nil }
        return Double(raw)
    }

    // MARK: Writes

    func replaceAll(with flags: [FeatureFlag]) {
        let mapped = Dictionary(flags.map { ($0.key, $0) }, uniquingKeysWith: { _, new in new })
        state.withLock { $0 = mapped }
    }

    func upsert(_ flag: FeatureFlag) {
        state.withLock { $0[flag.key] = flag }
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
