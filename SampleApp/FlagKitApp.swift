//
//  FlagKitApp.swift
//  FlagKit
//
//  Created by BitFuse on 06/08/2026.
//

import SwiftUI

@main
struct FlagKitApp: App {

    @State private var model = DemoModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                // Bootstrap the SDK once, on first appearance.
                .task { await model.bootstrap() }
        }
    }
}
