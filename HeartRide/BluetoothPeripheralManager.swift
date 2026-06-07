import Foundation
import CoreBluetooth
import os
import Combine
import UIKit
import WatchConnectivity

class BluetoothPeripheralManager: NSObject, ObservableObject {
    @Published var isAdvertising = false
    @Published var connectionCount = 0
    
    var peripheralManager: CBPeripheralManager!
    
    // Standard BLE Heart Rate Profile UUIDs
    let heartRateServiceUUID = CBUUID(string: "180D")
    let heartRateMeasurementCharacteristicUUID = CBUUID(string: "2A37")
    let bodySensorLocationCharacteristicUUID = CBUUID(string: "2A38")
    
    var measurementCharacteristic: CBMutableCharacteristic?
    
    // Timer to maintain 1Hz continuous broadcasting for strict bike computers
    private var heartRateTimer: Timer?
    private var currentBPM: Double = 0
    private var isServiceConfigured = false
    
    let logger = Logger(subsystem: "com.HeartRide.iOSApp", category: "BluetoothManager")
    
    override init() {
        super.init()
        // Initialize on main queue to ensure UI updates seamlessly
        peripheralManager = CBPeripheralManager(delegate: self, queue: .main)
    }
    
    func startAdvertising() {
        guard peripheralManager.state == .poweredOn else {
            logger.warning("Bluetooth is not powered on")
            return
        }
        
        if peripheralManager.isAdvertising { return }
        
        // We use a very short name so it leaves enough bytes in the primary advertisement 
        // packet for the ServiceUUID. "HRM" = 3 bytes.
        let advertisementData: [String: Any] = [
            CBAdvertisementDataServiceUUIDsKey: [heartRateServiceUUID],
            CBAdvertisementDataLocalNameKey: "HRM"
        ]
        
        peripheralManager.startAdvertising(advertisementData)
        isAdvertising = true
        logger.info("Started Advertising BLE Heart Rate Service")
    }
    
    func stopAdvertising() {
        peripheralManager.stopAdvertising()
        isAdvertising = false
        logger.info("Stopped Advertising")
    }
    
    private func setupService() {
        peripheralManager.removeAllServices()
        
        // --- 1. Device Information Service (180A) ---
        // Many bike computers consider a sensor invalid if it lacks Manufacturer Info.
        let deviceInfoServiceUUID = CBUUID(string: "180A")
        let manufacturerNameUUID = CBUUID(string: "2A29")
        let manufacturerCharacteristic = CBMutableCharacteristic(
            type: manufacturerNameUUID,
            properties: [.read],
            value: "HeartRide".data(using: .utf8),
            permissions: [.readable]
        )
        let deviceInfoService = CBMutableService(type: deviceInfoServiceUUID, primary: true)
        deviceInfoService.characteristics = [manufacturerCharacteristic]
        
        // --- 2. Heart Rate Service (180D) ---
        measurementCharacteristic = CBMutableCharacteristic(
            type: heartRateMeasurementCharacteristicUUID,
            properties: [.notify],
            value: nil,
            permissions: [.readable] // Some centrals require read to access descriptors
        )
        
        let locationCharacteristic = CBMutableCharacteristic(
            type: bodySensorLocationCharacteristicUUID,
            properties: [.read],
            value: Data([0x01]), // Chest
            permissions: [.readable]
        )
        
        let hrService = CBMutableService(type: heartRateServiceUUID, primary: true)
        hrService.characteristics = [measurementCharacteristic!, locationCharacteristic]
        
        // Add both services
        peripheralManager.add(deviceInfoService)
        peripheralManager.add(hrService)
    }
    
    func updateHeartRate(_ bpm: Double) {
        // Just store the latest value; the timer will send it at exactly 1Hz
        currentBPM = bpm
    }
    
    @objc private func sendHeartRatePayload() {
        guard isAdvertising, let characteristic = measurementCharacteristic else { return }
        
        // If we haven't received real data yet, send a 0 or keep sending the last known.
        let heartRateInt = UInt8(min(max(currentBPM, 0), 255))
        
        var payload = Data()
        payload.append(0x00) // Flags: UInt8 format
        payload.append(heartRateInt)
        
        peripheralManager.updateValue(payload, for: characteristic, onSubscribedCentrals: nil)
    }
}

extension BluetoothPeripheralManager: CBPeripheralManagerDelegate {
    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        switch peripheral.state {
        case .poweredOn:
            logger.info("Bluetooth Powered On")
            if !isServiceConfigured {
                setupService()
                isServiceConfigured = true
            }
        case .poweredOff:
            logger.info("Bluetooth Powered Off")
            isAdvertising = false
        default:
            break
        }
    }
    
    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        logger.info("Central subscribed: \(central.identifier)")
        DispatchQueue.main.async {
            self.connectionCount += 1
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            
            // Start 1Hz strict transmission to prevent GATT timeouts
            if self.heartRateTimer == nil {
                self.heartRateTimer = Timer.scheduledTimer(timeInterval: 1.0, target: self, selector: #selector(self.sendHeartRatePayload), userInfo: nil, repeats: true)
                // Fire immediately once
                self.sendHeartRatePayload()
            }
            
            if WCSession.default.isReachable {
                WCSession.default.sendMessage(["connectionStatus": true], replyHandler: nil)
            }
        }
    }
    
    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom characteristic: CBCharacteristic) {
        logger.info("Central unsubscribed: \(central.identifier)")
        DispatchQueue.main.async {
            self.connectionCount -= 1
            
            if self.connectionCount <= 0 {
                self.connectionCount = 0
                self.heartRateTimer?.invalidate()
                self.heartRateTimer = nil
            }
            
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.error)
            
            if WCSession.default.isReachable {
                WCSession.default.sendMessage(["connectionStatus": false], replyHandler: nil)
            }
        }
    }
}
