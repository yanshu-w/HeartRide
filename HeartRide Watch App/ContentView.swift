//
//  ContentView.swift
//  HeartRide Watch App
//
//  Created by yanshuWang on 2026/6/6.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var workoutManager: WorkoutManager
    
    var body: some View {
        VStack {
            Image(systemName: "heart.circle.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 40, height: 40)
                .foregroundColor(workoutManager.isRunning ? .red : Color("AccentColor"))
                .scaleEffect(workoutManager.isRunning && workoutManager.heartRate > 0 ? 1.1 : 1.0)
                .animation(workoutManager.isRunning ? Animation.easeInOut(duration: 0.5).repeatForever(autoreverses: true) : .default, value: workoutManager.heartRate)
            
            Text(workoutManager.heartRate > 0 ? String(format: "%.0f", workoutManager.heartRate) : "--")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundColor(workoutManager.heartRate > 0 ? .white : .gray)
            
            Text("BPM")
                .font(.caption)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Button(action: {
                if workoutManager.isRunning {
                    workoutManager.stopWorkout()
                } else {
                    workoutManager.startWorkout()
                }
            }) {
                Text(workoutManager.isRunning ? "Stop" : "Start")
                    .bold()
            }
            .tint(workoutManager.isRunning ? Color.red : Color("AccentColor"))
        }
        .onAppear {
            workoutManager.requestAuthorization()
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(WorkoutManager())
    }
}
