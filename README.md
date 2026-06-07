# HeartRide 🚴‍♂️⌚️

**HeartRide** is a powerful iOS and watchOS application that bridges the gap between your Apple Watch and professional cycling computers. It transforms your Apple Watch into a standard-compliant Bluetooth Low Energy (BLE) Heart Rate Monitor (HRM), allowing strict head units (like iGPSPORT, Garmin, and Wahoo) to receive real-time heart rate data without needing a physical chest strap.

## 🌟 Key Features

*   ⌚️ **Apple Watch Data Harvesting**
    *   Initiates an `HKWorkoutSession` to capture high-frequency, real-time heart rate data directly from the Apple Watch optical sensor.
    *   Collects outdoor GPS location data and builds an `HKWorkoutRoute` to map your ride.
*   📡 **Standard BLE HRM Spoofing**
    *   The iPhone acts as a robust BLE Peripheral bridge.
    *   Broadcasts a strict, Bluetooth SIG-compliant Heart Rate Profile (`180D`) and Device Information Service (`180A`).
    *   Mimics the GAP Appearance and characteristics of a physical chest strap (`Body Sensor Location: Chest`), bypassing the aggressive filtering rules of strict bike computers.
*   🔋 **Robust Background Execution (Zero Throttling)**
    *   Uses silent Background Location Tracking on the iPhone to prevent iOS from suspending the app or entering Deep Sleep.
    *   Allows you to lock your iPhone screen and put it in your pocket while maintaining a rock-solid, uninterrupted connection to the bike computer.
*   ⏱️ **Anti-Drop 1Hz Transmission**
    *   Implements a strict 1Hz continuous heart rate payload transmission loop (`GATT Timeout Prevention`).
    *   Satisfies the aggressive connection rules of bike computers that drop connections if data isn't received every second.
*   🍎 **Native Apple Health Integration**
    *   Automatically saves your full workout, calories burned, average HR, and a beautifully rendered GPS route map directly into the native Apple Fitness and Health apps.

## 🛠 Tech Stack

*   **Swift & SwiftUI**: Modern, declarative UI.
*   **CoreBluetooth**: For establishing the iPhone as a BLE GATT Server/Peripheral.
*   **HealthKit**: For workout sessions, route building, and saving fitness data.
*   **WatchConnectivity (`WCSession`)**: For real-time, low-latency data streaming between the Watch and iPhone.
*   **CoreLocation**: Used creatively for iOS background execution and WatchOS GPS tracking.

## 🚀 How to Use

1.  **Install & Launch**: Build the app to your iPhone and Apple Watch via Xcode.
2.  **Permissions**: Grant all required permissions on the first launch (Location: *Allow While Using App*, HealthKit: *Turn On All*, Bluetooth).
3.  **Start Workout**: Tap **"Start"** on your Apple Watch. (Ensure you are outdoors if you want to record a GPS route map).
4.  **Start Broadcasting**: Open the iPhone app and tap **"Start Broadcasting"**. You can now lock your phone screen.
5.  **Connect Bike Computer**: On your cycling head unit, search for a new Heart Rate Sensor. Connect to the device named **"HRM"**.

> [!WARNING]
> **BLE Privacy Limitation:** 
> Due to Apple's strict BLE Privacy mechanisms (Resolvable Private Address / RPA), the iPhone's Bluetooth MAC address will rotate if the app is completely force-closed and restarted. **You must re-pair the sensor on your bike computer before starting a new ride on a different day.** (If you just tap Stop/Start during a single ride without killing the app, it will reconnect instantly).

## 📄 License
MIT License
