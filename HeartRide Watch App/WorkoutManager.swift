import Foundation
import HealthKit
import WatchConnectivity
import CoreLocation
import WatchKit
import os
import Combine

class WorkoutManager: NSObject, ObservableObject {
    @Published var heartRate: Double = 0
    @Published var isRunning = false
    
    let healthStore = HKHealthStore()
    var session: HKWorkoutSession?
    var builder: HKLiveWorkoutBuilder?
    var routeBuilder: HKWorkoutRouteBuilder?
    var wcSession: WCSession?
    
    // GPS Tracking
    let locationManager = CLLocationManager()
    
    // Optimization: Deduplication
    var lastSentHeartRate: Double = 0
    var lastSentTime: Date = Date.distantPast
    
    let logger = Logger(subsystem: "com.HeartRide.WatchApp", category: "WorkoutManager")
    
    override init() {
        super.init()
        setupWatchConnectivity()
        setupLocationManager()
    }
    
    func setupWatchConnectivity() {
        if WCSession.isSupported() {
            wcSession = WCSession.default
            wcSession?.delegate = self
            wcSession?.activate()
        }
    }
    
    func setupLocationManager() {
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.allowsBackgroundLocationUpdates = true
    }
    
    func requestAuthorization() {
        let typesToShare: Set = [HKQuantityType.workoutType(), HKSeriesType.workoutRoute()]
        let typesToRead: Set = [HKQuantityType.quantityType(forIdentifier: .heartRate)!]
        
        healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead) { (success, error) in
            if !success {
                self.logger.error("HealthKit Authorization failed: \(String(describing: error))")
            }
        }
        
        // Request GPS Location permission
        locationManager.requestWhenInUseAuthorization()
    }
    
    func startWorkout() {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .cycling
        configuration.locationType = .outdoor
        
        do {
            session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
            builder = session?.associatedWorkoutBuilder()
            
            session?.delegate = self
            builder?.delegate = self
            builder?.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: configuration)
            
            let startDate = Date()
            session?.startActivity(with: startDate)
            builder?.beginCollection(withStart: startDate) { (success, error) in
                if success {
                    self.routeBuilder = HKWorkoutRouteBuilder(healthStore: self.healthStore, device: nil)
                    DispatchQueue.main.async {
                        self.isRunning = true
                    }
                    self.locationManager.startUpdatingLocation()
                }
            }
        } catch {
            logger.error("Failed to start workout: \(error.localizedDescription)")
        }
    }
    
    func stopWorkout() {
        locationManager.stopUpdatingLocation()
        session?.end()
        builder?.endCollection(withEnd: Date()) { (success, error) in
            self.builder?.finishWorkout { (workout, error) in
                if let workout = workout {
                    self.routeBuilder?.finishRoute(with: workout, metadata: nil) { (route, error) in
                        if let error = error {
                            self.logger.error("Failed to finish route: \(error.localizedDescription)")
                        }
                    }
                }
                
                DispatchQueue.main.async {
                    self.isRunning = false
                    self.heartRate = 0
                    self.lastSentHeartRate = 0
                }
            }
        }
    }
    
    func sendHeartRateToPhone(_ heartRate: Double) {
        let now = Date()
        let timeDiff = now.timeIntervalSince(lastSentTime)
        let hrDiff = abs(heartRate - lastSentHeartRate)
        
        // 1. Deduplication: Send only if HR changed by > 1 or 3 seconds have passed
        if hrDiff < 1.0 && timeDiff < 3.0 {
            return
        }
        
        lastSentHeartRate = heartRate
        lastSentTime = now
        
        guard let wcSession = wcSession else { return }
        let payload = ["heartRate": heartRate]
        
        if wcSession.isReachable {
            wcSession.sendMessage(payload, replyHandler: nil) { error in
                self.logger.warning("sendMessage failed, falling back to updateApplicationContext: \(error.localizedDescription)")
                // 5. Robust Fallback
                try? wcSession.updateApplicationContext(payload)
            }
        } else {
            // Fallback for when app is not in foreground on phone
            try? wcSession.updateApplicationContext(payload)
        }
    }
}

// MARK: - HKWorkoutSessionDelegate
extension WorkoutManager: HKWorkoutSessionDelegate {
    func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        DispatchQueue.main.async {
            self.isRunning = (toState == .running)
        }
    }
    
    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        logger.error("Workout Session Failed: \(error.localizedDescription)")
    }
}

// MARK: - HKLiveWorkoutBuilderDelegate
extension WorkoutManager: HKLiveWorkoutBuilderDelegate {
    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) { }
    
    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        for type in collectedTypes {
            guard let quantityType = type as? HKQuantityType else { continue }
            
            if quantityType == HKQuantityType.quantityType(forIdentifier: .heartRate) {
                if let statistics = workoutBuilder.statistics(for: quantityType),
                   let heartRate = statistics.mostRecentQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: HKUnit.minute())) {
                    DispatchQueue.main.async {
                        self.heartRate = heartRate
                    }
                    sendHeartRateToPhone(heartRate)
                }
            }
        }
    }
}

// MARK: - CLLocationManagerDelegate (GPS Tracking)
extension WorkoutManager: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let filteredLocations = locations.filter { $0.horizontalAccuracy < 50.0 }
        if !filteredLocations.isEmpty {
            routeBuilder?.insertRouteData(filteredLocations) { success, error in
                if let error = error {
                    self.logger.error("Failed to insert route data: \(error.localizedDescription)")
                }
            }
        }
    }
}

// MARK: - WCSessionDelegate
extension WorkoutManager: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) { }
    
    func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        // 4. Haptic Feedback from iPhone connection state
        if let isConnected = message["connectionStatus"] as? Bool {
            DispatchQueue.main.async {
                if isConnected {
                    WKInterfaceDevice.current().play(.success)
                } else {
                    WKInterfaceDevice.current().play(.failure)
                }
            }
        }
    }
}
