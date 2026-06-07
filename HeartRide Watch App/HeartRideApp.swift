//
//  HeartRideApp.swift
//  HeartRide Watch App
//
//  Created by yanshuWang on 2026/6/6.
//

import SwiftUI

@main
struct HeartRide_Watch_AppApp: App {
    @StateObject private var workoutManager = WorkoutManager()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(workoutManager)
        }
    }
}
