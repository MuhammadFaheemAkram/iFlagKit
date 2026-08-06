//
//  FlagKitLogger.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import os

/// Thin wrapper over `os.Logger`, gated on ``FlagKitConfig/debugMode``.
///
/// Kept internal so logging is an implementation detail; host apps only opt in
/// through `debugMode`.
struct FlagKitLogger: Sendable {

    private let logger = Logger(subsystem: "com.bitfuse.flagkit", category: "FlagKit")
    private let isEnabled: Bool

    init(enabled: Bool) {
        self.isEnabled = enabled
    }

    func log(_ message: @autoclosure () -> String) {
        guard isEnabled else { return }
        let text = message()
        logger.debug("\(text, privacy: .public)")
    }

    func warning(_ message: @autoclosure () -> String) {
        guard isEnabled else { return }
        let text = message()
        logger.warning("\(text, privacy: .public)")
    }
}
