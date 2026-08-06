//
//  FlagKitTests.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Testing
import Foundation
@testable import FlagKit

@Suite("FlagKit public surface — Phase 1")
struct FlagKitPublicSurfaceTests {

    @Test("initialize does not crash and leaves reads working")
    func initializeIsSafe() {
        FlagKit.initialize(config: FlagKitConfig(apiKey: "demo_key", debugMode: true))
        #expect(FlagKit.isEnabled("anything") == false)
    }

    @Test("typed getters fall back to caller defaults when no flags are loaded")
    func gettersReturnDefaults() {
        #expect(FlagKit.isEnabled("new_home_screen") == false)
        #expect(FlagKit.isEnabled("new_home_screen", default: true) == true)
        #expect(FlagKit.getInt("feed_page_size", default: 20) == 20)
        #expect(FlagKit.getString("home_theme", default: "classic") == "classic")
        #expect(FlagKit.getDouble("discount_percentage", default: 0.0) == 0.0)
        #expect(FlagKit.getValue("home_config") == nil)
    }

    @Test("per-user isEnabled resolves to the default before rollouts exist")
    func perUserDefault() {
        #expect(FlagKit.isEnabled("new_checkout", userId: "user_123") == false)
    }

    @Test("clearCache and shutdown are safe to call")
    func lifecycleIsSafe() {
        FlagKit.clearCache()
        FlagKit.shutdown()
        #expect(FlagKit.allFlags().isEmpty)
    }
}

@Suite("Public models")
struct PublicModelTests {

    @Test("FeatureFlag id mirrors its key")
    func featureFlagIdentity() {
        let flag = FeatureFlag(
            key: "new_home_screen",
            value: "true",
            type: .boolean,
            source: .remote,
            lastUpdated: Date(timeIntervalSince1970: 0)
        )
        #expect(flag.id == "new_home_screen")
        #expect(flag.id == flag.key)
    }

    @Test("FlagType and FlagSource round-trip through their raw values")
    func enumRawValues() {
        #expect(FlagType(rawValue: "boolean") == .boolean)
        #expect(FlagType(rawValue: "json") == .json)
        #expect(FlagType.allCases.count == 5)
        #expect(FlagSource(rawValue: "remote") == .remote)
        #expect(FlagSource.default.rawValue == "default")
    }

    @Test("FlagKitConfig exposes sensible defaults")
    func configDefaults() {
        let config = FlagKitConfig(apiKey: "k")
        #expect(config.apiKey == "k")
        #expect(config.refreshInterval == .seconds(3600))
        #expect(config.cacheExpiration == .seconds(86_400))
        #expect(config.debugMode == false)
    }
}

@Suite("FlagSnapshotStore — internal")
struct FlagSnapshotStoreTests {

    private func makeFlag(_ key: String, _ value: String, _ type: FlagType) -> FeatureFlag {
        FeatureFlag(key: key, value: value, type: type, source: .remote, lastUpdated: Date())
    }

    @Test("empty store returns nil for every typed accessor")
    func emptyStore() {
        let store = FlagSnapshotStore()
        #expect(store.boolValue(for: "x") == nil)
        #expect(store.intValue(for: "x") == nil)
        #expect(store.doubleValue(for: "x") == nil)
        #expect(store.stringValue(for: "x") == nil)
        #expect(store.count == 0)
    }

    @Test("typed accessors parse stored raw values")
    func typedParsing() {
        let store = FlagSnapshotStore()
        store.replaceAll(with: [
            makeFlag("b", "true", .boolean),
            makeFlag("i", "30", .int),
            makeFlag("d", "15.5", .double),
            makeFlag("s", "modern", .string)
        ])
        #expect(store.boolValue(for: "b") == true)
        #expect(store.intValue(for: "i") == 30)
        #expect(store.doubleValue(for: "d") == 15.5)
        #expect(store.stringValue(for: "s") == "modern")
        #expect(store.count == 4)
    }

    @Test("clear empties the store")
    func clearing() {
        let store = FlagSnapshotStore()
        store.upsert(makeFlag("b", "true", .boolean))
        #expect(store.count == 1)
        store.clear()
        #expect(store.count == 0)
    }

    @Test("bool parsing accepts common truthy/falsy spellings")
    func boolParsing() {
        #expect(FlagSnapshotStore.parseBool("TRUE") == true)
        #expect(FlagSnapshotStore.parseBool("1") == true)
        #expect(FlagSnapshotStore.parseBool("off") == false)
        #expect(FlagSnapshotStore.parseBool("maybe") == nil)
    }
}
