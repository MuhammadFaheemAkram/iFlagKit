//
//  Mappers.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

// MARK: - JSON helpers for persisted targeting rules

enum TargetingRuleCoding {

    static func encode(_ rules: [TargetingRule]) -> Data {
        (try? JSONEncoder().encode(rules)) ?? Data()
    }

    static func decode(_ data: Data) -> [TargetingRule] {
        guard !data.isEmpty else { return [] }
        return (try? JSONDecoder().decode([TargetingRule].self, from: data)) ?? []
    }
}

// MARK: - Domain value helpers

extension FeatureFlag {

    /// Returns a copy with a different resolved source, leaving everything else intact.
    func withSource(_ newSource: FlagSource) -> FeatureFlag {
        FeatureFlag(key: key, value: value, type: type, source: newSource, lastUpdated: lastUpdated)
    }
}

// MARK: - Persistence <-> Domain (FlagRecord)

extension FlagRecord {

    /// Builds a full record from a persisted entity.
    ///
    /// Unknown raw values degrade gracefully (`type` → `.string`, `source` →
    /// `.cache`) rather than dropping the flag — cache reads must never fail.
    init(entity: FlagEntity) {
        let flag = FeatureFlag(
            key: entity.key,
            value: entity.value,
            type: FlagType(rawValue: entity.typeRaw) ?? .string,
            source: FlagSource(rawValue: entity.sourceRaw) ?? .cache,
            lastUpdated: entity.lastUpdated
        )
        self.init(
            flag: flag,
            rolloutPercentage: entity.rolloutPercentage,
            targetingRules: TargetingRuleCoding.decode(entity.targetingRulesData)
        )
    }

    /// Builds a freshly-fetched record from a wire DTO.
    init(dto: FlagDTO, source: FlagSource = .remote, at date: Date) {
        let flag = FeatureFlag(
            key: dto.key,
            value: dto.value,
            type: FlagType(rawValue: dto.type) ?? .string,
            source: source,
            lastUpdated: date
        )
        self.init(
            flag: flag,
            rolloutPercentage: dto.rolloutPercentage ?? 100,
            targetingRules: dto.targetingRules ?? []
        )
    }
}

extension FlagEntity {

    /// Builds a fresh persistence entity from a full record.
    convenience init(record: FlagRecord) {
        self.init(
            key: record.key,
            value: record.value,
            typeRaw: record.type.rawValue,
            sourceRaw: record.source.rawValue,
            lastUpdated: record.lastUpdated,
            rolloutPercentage: record.rolloutPercentage,
            targetingRulesData: TargetingRuleCoding.encode(record.targetingRules)
        )
    }

    /// Copies mutable fields from a record onto an existing entity (upsert).
    func update(from record: FlagRecord) {
        value = record.value
        typeRaw = record.type.rawValue
        sourceRaw = record.source.rawValue
        lastUpdated = record.lastUpdated
        rolloutPercentage = record.rolloutPercentage
        targetingRulesData = TargetingRuleCoding.encode(record.targetingRules)
    }
}
