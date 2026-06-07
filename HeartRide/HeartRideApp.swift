//
//  HeartRideApp.swift
//  HeartRide
//
//  Created by yanshuWang on 2026/6/6.
//

import SwiftUI

@main
struct HeartRideApp: App {
    @StateObject private var bluetoothManager = BluetoothPeripheralManager()
    @StateObject private var phoneConnectivity = PhoneConnectivityManager()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(bluetoothManager)
                .environmentObject(phoneConnectivity)
                .onAppear {
                    // Link the two managers
                    phoneConnectivity.bluetoothManager = bluetoothManager
                    phoneConnectivity.setupBackgroundLocation()
                }
        }
    }
}
