//
//  VulcanDayApp.swift
//  VulcanDay
//
//  Created by tema on 16/11/26.
//

import SwiftUI

@main
struct VulcanDayApp: App {

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task { await EduVulcanSync.syncIfStale() }
            case .background:
                EduVulcanBackgroundRefresh.schedule()
            default:
                break
            }
        }
        .backgroundTask(.appRefresh(EduVulcanBackgroundRefresh.identifier)) {
            await EduVulcanBackgroundRefresh.run()
        }
    }
}
