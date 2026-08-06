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
}

/// Top-level shape of the bundled/remote payload.
struct RemoteFlagsPayload: Codable, Sendable, Equatable {
    let flags: [FlagDTO]
}
