//
//  RemoteConfigService.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

/// Errors the remote config layer can surface. All are recoverable — the
/// repository catches them and falls back to cache, so they never reach the host.
enum RemoteConfigError: Error, Sendable, Equatable {
    case unreachable
    case resourceMissing
    case decodingFailed
}

/// Retrofit-style seam over the remote config backend.
///
/// Structured so a real `URLSession`-based implementation could replace the fake
/// with zero changes to callers.
protocol RemoteConfigService: Sendable {
    func fetchFlags() async throws -> [FlagDTO]
}

/// Fake backend: bundled JSON + simulated latency, with an easy error toggle.
///
/// - `shouldThrowError` is `false` by default (per convention) and simulates an
///   unreachable network for offline-path testing.
/// - `overrideFlags` lets tests supply deterministic payloads without touching the bundle.
final class FakeRemoteConfigService: RemoteConfigService {

    private let shouldThrowError: Bool
    private let latency: Duration
    private let overrideFlags: [FlagDTO]?

    init(
        shouldThrowError: Bool = false,
        latency: Duration = .milliseconds(300),
        flags: [FlagDTO]? = nil
    ) {
        self.shouldThrowError = shouldThrowError
        self.latency = latency
        self.overrideFlags = flags
    }

    func fetchFlags() async throws -> [FlagDTO] {
        if latency > .zero {
            try? await Task.sleep(for: latency)
        }
        if shouldThrowError {
            throw RemoteConfigError.unreachable
        }
        if let overrideFlags {
            return overrideFlags
        }
        return try Self.loadBundledFlags()
    }

    /// Decodes the bundled `flags.json` shipped in the package resources.
    static func loadBundledFlags() throws -> [FlagDTO] {
        guard let url = Bundle.module.url(forResource: "flags", withExtension: "json") else {
            throw RemoteConfigError.resourceMissing
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(RemoteFlagsPayload.self, from: data).flags
        } catch {
            throw RemoteConfigError.decodingFailed
        }
    }
}
