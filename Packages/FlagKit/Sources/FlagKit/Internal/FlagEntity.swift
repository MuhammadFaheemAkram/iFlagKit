//
//  FlagEntity.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData

/// SwiftData persistence model for a cached flag.
///
/// This is the storage representation and is deliberately kept separate from the
/// public ``FeatureFlag`` domain value: `@Model` classes are reference types and
/// are not `Sendable`, so they must never leave the owning ``FlagStore`` actor —
/// callers only ever see `FeatureFlag`s mapped out of these entities.
@Model
final class FlagEntity {

    /// Unique flag identifier. `.unique` gives us upsert-on-conflict integrity.
    @Attribute(.unique) var key: String
    var value: String
    var typeRaw: String
    var sourceRaw: String
    var lastUpdated: Date
    /// Defaulted so adding these fields is a lightweight, non-breaking migration.
    var rolloutPercentage: Int = 100
    /// JSON-encoded `[TargetingRule]`. Stored as `Data` to sidestep SwiftData's
    /// handling of Codable-struct arrays and keep the mapping explicit.
    var targetingRulesData: Data = Data()

    init(
        key: String,
        value: String,
        typeRaw: String,
        sourceRaw: String,
        lastUpdated: Date,
        rolloutPercentage: Int = 100,
        targetingRulesData: Data = Data()
    ) {
        self.key = key
        self.value = value
        self.typeRaw = typeRaw
        self.sourceRaw = sourceRaw
        self.lastUpdated = lastUpdated
        self.rolloutPercentage = rolloutPercentage
        self.targetingRulesData = targetingRulesData
    }
}
