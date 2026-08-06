//
//  ContextBox.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import os

/// Synchronously-readable, thread-safe holder for the current ``EvaluationContext``.
///
/// Flag reads are synchronous (they can't hop onto the manager actor), and targeting
/// needs the context on that same fast path — so the context lives here behind a lock,
/// mirroring how ``FlagSnapshotStore`` backs the values.
final class ContextBox: Sendable {

    private let state = OSAllocatedUnfairLock(initialState: EvaluationContext())

    var context: EvaluationContext {
        state.withLock { $0 }
    }

    func set(_ context: EvaluationContext) {
        state.withLock { $0 = context }
    }

    func setUserId(_ userId: String?) {
        state.withLock { $0.userId = userId }
    }
}
