//
//  FlagStore.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import SwiftData

/// SwiftData-backed persistent store for cached flags.
///
/// `@ModelActor` gives us an actor that owns its own `ModelContext`, which is the
/// Swift 6 concurrency-safe way to use SwiftData off the main actor: all access is
/// serialized on the actor, and non-`Sendable` `FlagEntity` instances never escape
/// it — every method maps to/from the `Sendable` ``FeatureFlag`` value type.
///
/// The SDK owns its **own** container (`FlagKitCache.store` in Application Support),
/// so it never collides with a host app's SwiftData stack.
@ModelActor
actor FlagStore {

    /// Inserts new flags and updates existing ones (matched by `key`).
    func saveAll(_ records: [FlagRecord]) throws {
        for record in records {
            let key = record.key
            let descriptor = FetchDescriptor<FlagEntity>(predicate: #Predicate { $0.key == key })
            if let existing = try modelContext.fetch(descriptor).first {
                existing.update(from: record)
            } else {
                modelContext.insert(FlagEntity(record: record))
            }
        }
        try modelContext.save()
    }

    /// All cached flags, sorted by key for stable ordering.
    func fetchAll() throws -> [FlagRecord] {
        let descriptor = FetchDescriptor<FlagEntity>(sortBy: [SortDescriptor(\.key)])
        return try modelContext.fetch(descriptor).map(FlagRecord.init(entity:))
    }

    /// A single cached flag by key, or `nil` if absent.
    func fetch(key: String) throws -> FlagRecord? {
        let descriptor = FetchDescriptor<FlagEntity>(predicate: #Predicate { $0.key == key })
        return try modelContext.fetch(descriptor).first.map(FlagRecord.init(entity:))
    }

    /// Number of cached flags.
    func count() throws -> Int {
        try modelContext.fetchCount(FetchDescriptor<FlagEntity>())
    }

    /// Removes every cached flag.
    func clear() throws {
        try modelContext.delete(model: FlagEntity.self)
        try modelContext.save()
    }
}

/// Builds SwiftData containers for the SDK's flag cache.
enum FlagStoreFactory {

    /// - Parameter inMemory: when `true`, nothing is written to disk (used by tests).
    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema([FlagEntity.self])
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else {
            let url = URL.applicationSupportDirectory.appending(path: "FlagKitCache.store")
            configuration = ModelConfiguration(schema: schema, url: url)
        }
        return try ModelContainer(for: schema, configurations: configuration)
    }
}
