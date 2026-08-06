//
//  FlagDTO.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Wire model for a flag as returned by the remote config backend.
///
/// Kept separate from the persistence (`FlagEntity`) and domain (`FeatureFlag`)
/// representations per the layered-model convention — a change to the backend
/// contract touches only this type and its mapper.
struct FlagDTO: Codable, Sendable, Equatable {
    let key: String
    let value: String
    let type: String
    /// Optional on the wire; absent means fully rolled out (100%).
    let rolloutPercentage: Int?
    /// Optional on the wire; absent means no targeting restriction.
    let targetingRules: [TargetingRule]?

    init(
        key: String,
        value: String,
        type: String,
        rolloutPercentage: Int? = nil,
        targetingRules: [TargetingRule]? = nil
    ) {
        self.key = key
        self.value = value
        self.type = type
        self.rolloutPercentage = rolloutPercentage
        self.targetingRules = targetingRules
    }
}

/// Top-level shape of the bundled/remote payload.
struct RemoteFlagsPayload: Codable, Sendable, Equatable {
    let flags: [FlagDTO]
}
