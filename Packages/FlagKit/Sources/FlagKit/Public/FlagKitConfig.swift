//
//  FlagKitConfig.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Configuration used to bootstrap the SDK via ``FlagKit/initialize(config:)``.
///
/// A value type so it can cross concurrency domains freely; the SDK captures a
/// copy at initialization time.
public struct FlagKitConfig: Sendable {

    /// Identifies the calling app to the (fake) remote config backend.
    public var apiKey: String

    /// How often the SDK auto-refreshes flags from remote. Wired up in a later phase.
    public var refreshInterval: Duration

    /// How long a cached flag set is considered usable before it is treated as expired.
    public var cacheExpiration: Duration

    /// When `true`, the SDK emits diagnostic logging through `os.Logger`.
    public var debugMode: Bool

    public init(
        apiKey: String,
        refreshInterval: Duration = .seconds(3600),
        cacheExpiration: Duration = .seconds(86_400),
        debugMode: Bool = false
    ) {
        self.apiKey = apiKey
        self.refreshInterval = refreshInterval
        self.cacheExpiration = cacheExpiration
        self.debugMode = debugMode
    }
}
