//
//  ContentView.swift
//  HeartRide
//
//  Created by yanshuWang on 2026/6/6.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var bluetoothManager: BluetoothPeripheralManager
    @EnvironmentObject var phoneConnectivity: PhoneConnectivityManager
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "heart.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 60, height: 60)
                .foregroundColor(Color("AccentColor"))
            
            Text("HeartRide")
                .font(.largeTitle)
                .bold()
            
            VStack {
                Text("Current BPM")
                    .font(.headline)
                    .foregroundColor(.secondary)
                
                Text(phoneConnectivity.heartRate > 0 ? String(format: "%.0f", phoneConnectivity.heartRate) : "--")
                    .font(.system(size: 60, weight: .bold, design: .rounded))
                    .foregroundColor(phoneConnectivity.heartRate > 0 ? .red : .primary)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color.secondary.opacity(0.1))
            .cornerRadius(15)
            
            // Watch Status Section
            VStack(spacing: 15) {
                HStack {
                    Text("Watch App")
                    Spacer()
                    if phoneConnectivity.isWatchReachable {
                        Text("Reachable").foregroundColor(.green).bold()
                    } else {
                        Text("Background/Unreachable").foregroundColor(.orange).bold()
                    }
                }
                
                HStack {
                    Text("Last Data Received")
                    Spacer()
                    if let lastTime = phoneConnectivity.lastReceivedTime {
                        Text(lastTime, style: .time).bold()
                    } else {
                        Text("Waiting...").foregroundColor(.gray).bold()
                    }
                }
            }
            .padding()
            .background(Color.secondary.opacity(0.1))
            .cornerRadius(15)
            
            // Bluetooth Status Section
            VStack(spacing: 15) {
                HStack {
                    Text("BLE Advertising")
                    Spacer()
                    if bluetoothManager.isAdvertising {
                        Text("Active").foregroundColor(.green).bold()
                    } else {
                        Text("Stopped").foregroundColor(.red).bold()
                    }
                }
                
                HStack {
                    Text("Connections")
                    Spacer()
                    Text("\(bluetoothManager.connectionCount)").bold()
                }
            }
            .padding()
            .background(Color.secondary.opacity(0.1))
            .cornerRadius(15)
            
            Button(action: {
                if bluetoothManager.isAdvertising {
                    bluetoothManager.stopAdvertising()
                } else {
                    bluetoothManager.startAdvertising()
                }
            }) {
                Text(bluetoothManager.isAdvertising ? "Stop Broadcasting" : "Start Broadcasting")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(bluetoothManager.isAdvertising ? Color.red : Color("AccentColor"))
                    .cornerRadius(10)
            }
            .padding(.top, 10)
            
            Spacer()
        }
        .padding()
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(BluetoothPeripheralManager())
            .environmentObject(PhoneConnectivityManager())
    }
}
