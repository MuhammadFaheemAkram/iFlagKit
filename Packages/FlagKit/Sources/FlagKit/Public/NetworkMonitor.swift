//
//  NetworkMonitor.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation
import Network
import os

/// Abstraction over connectivity so the SDK can serve cached flags when offline and
/// refresh when back online.
///
/// `isOnline` is a continuous stream of reachability changes (used to auto-refresh on
/// reconnect); `currentValue` is the synchronous latest state, used to gate a manual
/// `refresh()` deterministically without awaiting the stream.
public protocol NetworkMonitor: Sendable {
    var isOnline: AsyncStream<Bool> { get }
    var currentValue: Bool { get }
}

/// Real monitor backed by `NWPathMonitor`.
public final class NWNetworkMonitor: NetworkMonitor, @unchecked Sendable {

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.bitfuse.flagkit.network")
    private let state = OSAllocatedUnfairLock(initialState: true)
    private let continuation: AsyncStream<Bool>.Continuation

    public let isOnline: AsyncStream<Bool>

    public init() {
        let (stream, continuation) = AsyncStream<Bool>.makeStream(bufferingPolicy: .bufferingNewest(1))
        self.isOnline = stream
        self.continuation = continuation

        monitor.pathUpdateHandler = { [state, continuation] path in
            let online = path.status == .satisfied
            state.withLock { $0 = online }
            continuation.yield(online)
        }
        monitor.start(queue: queue)
    }

    public var currentValue: Bool {
        state.withLock { $0 }
    }

    deinit {
        monitor.cancel()
        continuation.finish()
    }
}

/// Controllable monitor for the demo dashboard's online/offline toggle and for tests.
public final class FakeNetworkMonitor: NetworkMonitor, @unchecked Sendable {

    private let state = OSAllocatedUnfairLock(initialState: true)
    private let continuation: AsyncStream<Bool>.Continuation

    public let isOnline: AsyncStream<Bool>

    public init(isOnline initial: Bool = true) {
        let (stream, continuation) = AsyncStream<Bool>.makeStream(bufferingPolicy: .bufferingNewest(1))
        self.isOnline = stream
        self.continuation = continuation
        state.withLock { $0 = initial }
        continuation.yield(initial)
    }

    public var currentValue: Bool {
        state.withLock { $0 }
    }

    /// Flips connectivity — drives the dashboard toggle.
    public func setOnline(_ online: Bool) {
        state.withLock { $0 = online }
        continuation.yield(online)
    }
}
