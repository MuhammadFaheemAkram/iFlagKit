//
//  FlagKitApp.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import SwiftUI
import FlagKit

@main
struct FlagKitApp: App {

    init() {
        // Bootstrap the SDK once, at launch. Reads elsewhere in the app are safe
        // even before this completes — they fall back to the caller's default.
        FlagKit.initialize(
            config: FlagKitConfig(apiKey: "demo_key", debugMode: true)
        )
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
