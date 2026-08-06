//
//  ContentView.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import SwiftUI
import FlagKit

/// Debug dashboard for the sample app.
///
/// Demonstrates the SDK end-to-end: typed reads resolve against the live snapshot
/// (cache on launch, remote after a refresh), each flag shows its resolved source,
/// and the cache section reflects freshness. The richer dashboard (rollout info,
/// network toggle, userId control) lands in Phase 5.
struct ContentView: View {

    @State private var flags: [FeatureFlag] = FlagKit.allFlags()
    @State private var sampleReads: [SampleRead] = []
    @State private var cacheStatus: CacheStatus = .empty
    @State private var lastRefresh: Date?
    @State private var isRefreshing = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(sampleReads) { read in
                        LabeledContent(read.key, value: read.value)
                            .font(.callout.monospaced())
                    }
                } header: {
                    Text("Resolved values")
                } footer: {
                    Text("Typed reads fall back to the caller's default until flags are cached or refreshed.")
                }

                Section("Cache") {
                    LabeledContent("Status", value: cacheStatus.rawValue.capitalized)
                    LabeledContent("Last refresh", value: lastRefresh?.formatted(date: .abbreviated, time: .standard) ?? "never")
                }

                Section("Loaded flags (\(flags.count))") {
                    if flags.isEmpty {
                        ContentUnavailableView(
                            "No flags loaded",
                            systemImage: "flag.slash",
                            description: Text("Tap Refresh to fetch from the remote config service.")
                        )
                    } else {
                        ForEach(flags) { flag in
                            LabeledContent {
                                Text(flag.value).monospaced()
                            } label: {
                                Text(flag.key)
                                Text("\(flag.type.rawValue) · \(flag.source.rawValue)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("FlagKit Debug")
            .task { await reloadState() }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Clear", systemImage: "trash") {
                        FlagKit.clearCache()
                        Task { await reloadState() }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Refresh", systemImage: "arrow.clockwise") {
                        Task {
                            isRefreshing = true
                            await FlagKit.refresh()
                            await reloadState()
                            isRefreshing = false
                        }
                    }
                    .disabled(isRefreshing)
                }
            }
        }
    }

    private func reloadState() async {
        flags = FlagKit.allFlags()
        cacheStatus = await FlagKit.cacheStatus()
        lastRefresh = await FlagKit.lastRefreshDate()
        sampleReads = [
            SampleRead(key: "new_home_screen", value: String(FlagKit.isEnabled("new_home_screen"))),
            SampleRead(key: "feed_page_size", value: String(FlagKit.getInt("feed_page_size", default: 20))),
            SampleRead(key: "home_theme", value: FlagKit.getString("home_theme", default: "classic")),
            SampleRead(key: "discount_percentage", value: String(FlagKit.getDouble("discount_percentage", default: 0.0)))
        ]
    }
}

private struct SampleRead: Identifiable {
    let key: String
    let value: String
    var id: String { key }
}

#Preview {
    ContentView()
}
