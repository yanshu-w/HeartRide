import Foundation
import WatchConnectivity
import os
import Combine
import CoreLocation

class PhoneConnectivityManager: NSObject, ObservableObject {
    @Published var heartRate: Double = 0
    @Published var isWatchReachable: Bool = false
    @Published var lastReceivedTime: Date? = nil
    
    var wcSession: WCSession?
    var bluetoothManager: BluetoothPeripheralManager?
    
    // Background execution via Location
    private let locationManager = CLLocationManager()
    private var cancellables = Set<AnyCancellable>()
    
    let logger = Logger(subsystem: "com.HeartRide.iOSApp", category: "PhoneConnectivityManager")
    
    override init() {
        super.init()
        setupWatchConnectivity()
    }
    
    func setupWatchConnectivity() {
        if WCSession.isSupported() {
            wcSession = WCSession.default
            wcSession?.delegate = self
            wcSession?.activate()
        }
    }
    
    func setupBackgroundLocation() {
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.allowsBackgroundLocationUpdates = true
        locationManager.pausesLocationUpdatesAutomatically = false
        locationManager.requestWhenInUseAuthorization()
        
        // Listen to Bluetooth broadcasting state to start/stop location tracking
        bluetoothManager?.$isAdvertising
            .sink { [weak self] isAdvertising in
                if isAdvertising {
                    self?.logger.info("Starting background location to keep app alive")
                    self?.locationManager.startUpdatingLocation()
                } else {
                    self?.logger.info("Stopping background location")
                    self?.locationManager.stopUpdatingLocation()
                }
            }
            .store(in: &cancellables)
    }
}

// MARK: - CLLocationManagerDelegate
extension PhoneConnectivityManager: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // We don't need to do anything with the locations. 
        // Just receiving them keeps the app completely awake in the background!
    }
}

extension PhoneConnectivityManager: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error = error {
            logger.error("WCSession activation failed: \(error.localizedDescription)")
        }
        DispatchQueue.main.async {
            self.isWatchReachable = session.isReachable
            
            // Recover last known heart rate immediately upon restart
            if let hr = session.receivedApplicationContext["heartRate"] as? Double {
                self.heartRate = hr
                self.bluetoothManager?.updateHeartRate(hr)
            }
        }
    }
    
    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isWatchReachable = session.isReachable
        }
    }
    
    func sessionDidBecomeInactive(_ session: WCSession) { }
    
    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    
    func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        if let hr = message["heartRate"] as? Double {
            DispatchQueue.main.async {
                self.heartRate = hr
                self.lastReceivedTime = Date()
                self.bluetoothManager?.updateHeartRate(hr)
            }
        }
    }
    
    // For background transfer when WCSession is not immediately reachable
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String : Any] = [:]) {
        if let hr = userInfo["heartRate"] as? Double {
            DispatchQueue.main.async {
                self.heartRate = hr
                self.lastReceivedTime = Date()
                self.bluetoothManager?.updateHeartRate(hr)
            }
        }
    }
    
    // Fallback when phone was killed/restarted and watch used updateApplicationContext
    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String : Any]) {
        if let hr = applicationContext["heartRate"] as? Double {
            DispatchQueue.main.async {
                self.heartRate = hr
                self.lastReceivedTime = Date()
                self.bluetoothManager?.updateHeartRate(hr)
            }
        }
    }
}
