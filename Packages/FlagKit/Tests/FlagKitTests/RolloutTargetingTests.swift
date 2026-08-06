//
//  RolloutTargetingTests.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Testing
import Foundation
@testable import FlagKit

// MARK: - Rollout: determinism & distribution

@Suite("RolloutEvaluator — determinism & distribution")
struct RolloutEvaluatorTests {

    private let rollout = RolloutEvaluator()

    @Test("same key + userId always yields the same bucket")
    func deterministicBucket() {
        let first = rollout.bucket(key: "new_checkout", userId: "user_123")
        for _ in 0..<100 {
            #expect(rollout.bucket(key: "new_checkout", userId: "user_123") == first)
        }
        #expect((0...99).contains(first))
    }

    @Test("different keys bucket a user independently")
    func perKeyIndependence() {
        // Not guaranteed to differ, but must each be stable and in range.
        let a = rollout.bucket(key: "flag_a", userId: "user_1")
        let b = rollout.bucket(key: "flag_b", userId: "user_1")
        #expect((0...99).contains(a))
        #expect((0...99).contains(b))
        #expect(rollout.bucket(key: "flag_a", userId: "user_1") == a)
    }

    @Test("0% excludes everyone and 100% includes everyone")
    func edges() {
        for i in 0..<500 {
            let id = "user_\(i)"
            #expect(rollout.isIncluded(key: "k", userId: id, percentage: 0) == false)
            #expect(rollout.isIncluded(key: "k", userId: id, percentage: 100) == true)
        }
    }

    @Test("inclusion is monotonic: raising the percentage never drops a user")
    func monotonic() {
        let id = "user_42"
        let bucket = rollout.bucket(key: "k", userId: id)
        // Once included at percentage p, still included at any p' >= p.
        for percentage in 0...100 {
            let included = rollout.isIncluded(key: "k", userId: id, percentage: percentage)
            #expect(included == (percentage >= 100 || (percentage > 0 && bucket < percentage)))
        }
    }

    @Test("distribution roughly matches the percentage across many ids", arguments: [10, 25, 50, 75])
    func distribution(percentage: Int) {
        let total = 10_000
        var included = 0
        for i in 0..<total where rollout.isIncluded(key: "feature", userId: "user_\(i)", percentage: percentage) {
            included += 1
        }
        let ratio = Double(included) / Double(total) * 100
        // Deterministic hash over 10k ids — allow ±3 percentage points.
        #expect(abs(ratio - Double(percentage)) < 3.0)
    }
}

// MARK: - Targeting

@Suite("TargetingEvaluator")
struct TargetingEvaluatorTests {

    private let evaluator = TargetingEvaluator()

    private func rule(_ attribute: TargetingRule.Attribute, _ op: TargetingRule.Operator, _ value: String) -> TargetingRule {
        TargetingRule(attribute: attribute, operator: op, value: value)
    }

    @Test("no rules always matches")
    func emptyMatches() {
        #expect(evaluator.matches(rules: [], context: EvaluationContext()) == true)
    }

    @Test("country equals")
    func countryEquals() {
        let rules = [rule(.country, .equals, "PK")]
        #expect(evaluator.matches(rules: rules, context: EvaluationContext(country: "PK")))
        #expect(!evaluator.matches(rules: rules, context: EvaluationContext(country: "US")))
        #expect(!evaluator.matches(rules: rules, context: EvaluationContext())) // missing → no match
    }

    @Test("userId suffix")
    func userIdSuffix() {
        let rules = [rule(.userId, .hasSuffix, "5")]
        #expect(evaluator.matches(rules: rules, context: EvaluationContext(userId: "user_5")))
        #expect(evaluator.matches(rules: rules, context: EvaluationContext(userId: "abc25")))
        #expect(!evaluator.matches(rules: rules, context: EvaluationContext(userId: "user_1")))
    }

    @Test("appVersion >= comparison")
    func versionGreaterOrEqual() {
        let rules = [rule(.appVersion, .greaterThanOrEqual, "2.0")]
        #expect(evaluator.matches(rules: rules, context: EvaluationContext(appVersion: "2.0")))
        #expect(evaluator.matches(rules: rules, context: EvaluationContext(appVersion: "2.1.3")))
        #expect(evaluator.matches(rules: rules, context: EvaluationContext(appVersion: "3.0")))
        #expect(!evaluator.matches(rules: rules, context: EvaluationContext(appVersion: "1.9")))
    }

    @Test("multiple rules combine with AND")
    func andCombination() {
        let rules = [rule(.country, .equals, "PK"), rule(.userId, .hasSuffix, "5")]
        #expect(evaluator.matches(rules: rules, context: EvaluationContext(userId: "u5", country: "PK")))
        #expect(!evaluator.matches(rules: rules, context: EvaluationContext(userId: "u1", country: "PK")))
        #expect(!evaluator.matches(rules: rules, context: EvaluationContext(userId: "u5", country: "US")))
    }

    @Test("version comparison helper", arguments: [
        ("2.0", "2.0", 0),
        ("2.0", "2.0.0", 0),
        ("2.1", "2.0", 1),
        ("1.9", "2.0", -1),
        ("10.0", "9.9", 1)
    ])
    func versionCompare(a: String, b: String, expected: Int) {
        #expect(TargetingEvaluator.compareVersions(a, b) == expected)
    }
}

// MARK: - Combined evaluation engine

@Suite("FlagEvaluator — combined engine")
struct FlagEvaluatorTests {

    private let evaluator = FlagEvaluator()

    private func record(
        _ value: String,
        rollout: Int = 100,
        rules: [TargetingRule] = []
    ) -> FlagRecord {
        FlagRecord(
            flag: FeatureFlag(key: "k", value: value, type: .boolean, source: .remote, lastUpdated: Date()),
            rolloutPercentage: rollout,
            targetingRules: rules
        )
    }

    @Test("falsy base value is always off")
    func falsyBase() {
        #expect(evaluator.isEnabled(record: record("false"), context: EvaluationContext(), default: false) == false)
    }

    @Test("fully rolled out, no targeting → on")
    func simpleOn() {
        #expect(evaluator.isEnabled(record: record("true"), context: EvaluationContext(), default: false) == true)
    }

    @Test("targeting gates the result")
    func targetingGate() {
        let rec = record("true", rules: [TargetingRule(attribute: .country, operator: .equals, value: "PK")])
        #expect(evaluator.isEnabled(record: rec, context: EvaluationContext(country: "PK"), default: false) == true)
        #expect(evaluator.isEnabled(record: rec, context: EvaluationContext(country: "US"), default: false) == false)
    }

    @Test("rollout gates a targeted-in user by their bucket")
    func rolloutGate() {
        let rec = record("true", rollout: 50)
        let rollout = RolloutEvaluator()
        // The engine's decision must equal the raw bucket decision for a given user.
        for i in 0..<200 {
            let id = "user_\(i)"
            let expected = rollout.isIncluded(key: "k", userId: id, percentage: 50)
            let actual = evaluator.isEnabled(record: rec, context: EvaluationContext(userId: id), default: false)
            #expect(actual == expected)
        }
    }

    @Test("partial rollout with no userId falls back to base (on)")
    func partialRolloutNoUser() {
        let rec = record("true", rollout: 25)
        #expect(evaluator.isEnabled(record: rec, context: EvaluationContext(), default: false) == true)
    }

    @Test("0% rollout is off even for a targeted-in user")
    func zeroRollout() {
        let rec = record("true", rollout: 0)
        #expect(evaluator.isEnabled(record: rec, context: EvaluationContext(userId: "u"), default: false) == false)
    }

    @Test("absent flag returns the caller default")
    func absentUsesDefault() {
        // Simulated by the facade, but verify base fallback for a missing bool value.
        let rec = record("not_a_bool")
        #expect(evaluator.isEnabled(record: rec, context: EvaluationContext(), default: true) == true)
    }
}

// MARK: - Rollout/targeting survive the pipeline

@Suite("Rollout & targeting persistence")
struct RolloutTargetingPersistenceTests {

    private func makeInMemoryStore() throws -> FlagStore {
        FlagStore(modelContainer: try FlagStoreFactory.makeContainer(inMemory: true))
    }

    @Test("store persists and reloads rollout percentage and targeting rules")
    func storeRoundTrip() async throws {
        let store = try makeInMemoryStore()
        let rules = [TargetingRule(attribute: .country, operator: .equals, value: "PK")]
        let record = FlagRecord(
            flag: FeatureFlag(key: "beta", value: "true", type: .boolean, source: .remote, lastUpdated: Date()),
            rolloutPercentage: 42,
            targetingRules: rules
        )
        try await store.saveAll([record])

        let loaded = try await store.fetch(key: "beta")
        #expect(loaded?.rolloutPercentage == 42)
        #expect(loaded?.targetingRules == rules)
    }

    @Test("repository refresh carries rollout & targeting from the DTO into records")
    func refreshCarriesMetadata() async throws {
        let dtos = [
            FlagDTO(key: "new_checkout", value: "true", type: "boolean", rolloutPercentage: 50),
            FlagDTO(
                key: "beta_banner",
                value: "true",
                type: "boolean",
                targetingRules: [TargetingRule(attribute: .country, operator: .equals, value: "PK")]
            )
        ]
        let repository = DefaultFlagRepository(
            remote: FakeRemoteConfigService(latency: .zero, flags: dtos),
            store: try makeInMemoryStore(),
            metadata: UserDefaultsMetadataStore(defaults: UserDefaults(suiteName: "flagkit.tests.\(#function)")!),
            policy: CachePolicy(refreshInterval: 60, cacheExpiration: 600),
            logger: FlagKitLogger(enabled: false)
        )

        let records = try await repository.refresh()
        let checkout = records.first { $0.key == "new_checkout" }
        let banner = records.first { $0.key == "beta_banner" }
        #expect(checkout?.rolloutPercentage == 50)
        #expect(banner?.targetingRules.first?.value == "PK")
    }
}
