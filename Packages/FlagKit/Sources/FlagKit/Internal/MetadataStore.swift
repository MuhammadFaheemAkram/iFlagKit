//
//  MetadataStore.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Lightweight persistent metadata about the cache (currently: when it was last
/// written). Modeled behind a protocol so tests can substitute an in-memory fake
/// and so views/other layers never touch `UserDefaults` directly.
protocol MetadataStore: Sendable {
    func lastRefreshDate() -> Date?
    func setLastRefreshDate(_ date: Date?)
}

/// `UserDefaults`-backed metadata store. `UserDefaults` is documented as
/// thread-safe, hence `@unchecked Sendable`.
final class UserDefaultsMetadataStore: MetadataStore, @unchecked Sendable {

    private let defaults: UserDefaults
    private let lastRefreshKey = "com.bitfuse.flagkit.lastRefresh"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func lastRefreshDate() -> Date? {
        let timestamp = defaults.double(forKey: lastRefreshKey)
        return timestamp == 0 ? nil : Date(timeIntervalSince1970: timestamp)
    }

    func setLastRefreshDate(_ date: Date?) {
        if let date {
            defaults.set(date.timeIntervalSince1970, forKey: lastRefreshKey)
        } else {
            defaults.removeObject(forKey: lastRefreshKey)
        }
    }
}
