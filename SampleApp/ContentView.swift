//
//  ContentView.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import SwiftUI
import FlagKit

/// Placeholder debug dashboard for Phase 1.
///
/// It demonstrates that the sample app links the FlagKit SDK and can call the
/// public API. Because no storage or remote pipeline exists yet, every read
/// resolves to the caller's default and the flag list is empty. The real
/// dashboard (values, sources, cache status, rollout controls) lands in Phase 5.
struct ContentView: View {

    @State private var flags: [FeatureFlag] = FlagKit.allFlags()
    @State private var cacheStatus: CacheStatus = .empty
    @State private var lastRefresh: Date?
    @State private var isRefreshing = false

    private let sampleReads: [SampleRead] = [
        SampleRead(key: "new_home_screen", value: String(FlagKit.isEnabled("new_home_screen"))),
        SampleRead(key: "feed_page_size", value: String(FlagKit.getInt("feed_page_size", default: 20))),
        SampleRead(key: "home_theme", value: FlagKit.getString("home_theme", default: "classic")),
        SampleRead(key: "discount_percentage", value: String(FlagKit.getDouble("discount_percentage", default: 0.0)))
    ]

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
                    Text("Phase 1: all reads fall back to the caller's default — the storage and remote layers arrive in later phases.")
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
                            description: Text("Remote config and caching land in Phases 2–3.")
                        )
                    } else {
                        ForEach(flags) { flag in
                            LabeledContent(flag.key, value: flag.value)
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
