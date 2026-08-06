//
//  EvaluationContext.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// The attributes a flag's targeting rules and rollout are evaluated against.
///
/// The host sets this via ``FlagKit/setContext(_:)`` (or lets the SDK derive a
/// default at `initialize`). `userId` also drives deterministic percentage
/// rollouts; the `isEnabled(_:userId:)` overload supplies it per call.
public struct EvaluationContext: Sendable, Equatable {

    public var userId: String?
    public var country: String?
    public var appVersion: String?

    /// Escape hatch for custom attributes (not consulted by the built-in rule
    /// attributes, reserved for future rule kinds).
    public var attributes: [String: String]

    public init(
        userId: String? = nil,
        country: String? = nil,
        appVersion: String? = nil,
        attributes: [String: String] = [:]
    ) {
        self.userId = userId
        self.country = country
        self.appVersion = appVersion
        self.attributes = attributes
    }
}

extension EvaluationContext {

    /// Builds a context pre-filled from the device locale and host app version,
    /// so targeting works out of the box.
    static func makeDefault(userId: String? = nil) -> EvaluationContext {
        EvaluationContext(
            userId: userId,
            country: Locale.current.region?.identifier,
            appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        )
    }
}
