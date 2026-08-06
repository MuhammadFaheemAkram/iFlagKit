//
//  Mappers.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

// MARK: - Persistence <-> Domain

extension FeatureFlag {

    /// Builds a domain flag from a persisted entity.
    ///
    /// Unknown raw values degrade gracefully (`type` → `.string`, `source` →
    /// `.cache`) rather than dropping the flag — cache reads must never fail.
    init(entity: FlagEntity) {
        self.init(
            key: entity.key,
            value: entity.value,
            type: FlagType(rawValue: entity.typeRaw) ?? .string,
            source: FlagSource(rawValue: entity.sourceRaw) ?? .cache,
            lastUpdated: entity.lastUpdated
        )
    }

    /// Returns a copy with a different resolved source, leaving everything else intact.
    ///
    /// Used when serving persisted flags: on disk a flag may record where it
    /// originally came from, but once read back out of the cache its *resolved*
    /// source is `.cache`.
    func withSource(_ newSource: FlagSource) -> FeatureFlag {
        FeatureFlag(
            key: key,
            value: value,
            type: type,
            source: newSource,
            lastUpdated: lastUpdated
        )
    }
}

// MARK: - Wire -> Domain

extension FeatureFlag {

    /// Builds a freshly-fetched domain flag from a wire DTO.
    ///
    /// Unknown type strings degrade to `.string` rather than dropping the flag.
    init(dto: FlagDTO, source: FlagSource = .remote, at date: Date) {
        self.init(
            key: dto.key,
            value: dto.value,
            type: FlagType(rawValue: dto.type) ?? .string,
            source: source,
            lastUpdated: date
        )
    }
}

extension FlagEntity {

    /// Builds a fresh persistence entity from a domain flag.
    convenience init(flag: FeatureFlag) {
        self.init(
            key: flag.key,
            value: flag.value,
            typeRaw: flag.type.rawValue,
            sourceRaw: flag.source.rawValue,
            lastUpdated: flag.lastUpdated
        )
    }

    /// Copies mutable fields from a domain flag onto an existing entity (upsert).
    func update(from flag: FeatureFlag) {
        value = flag.value
        typeRaw = flag.type.rawValue
        sourceRaw = flag.source.rawValue
        lastUpdated = flag.lastUpdated
    }
}
