import Foundation
import UIKit

// Linked only into the local phone measurement target.
@_cdecl("city_begin_metrics")
public func cityBeginMetrics() {
    DispatchQueue.main.async {
        let mode = ProcessInfo.processInfo.environment["CITY_QA_SESSION"] ?? ""
        let stress = ["load", "interrupt", "reload"].contains(mode)
        if mode == "interrupt" || mode == "load" {
            let life = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("qa-native.csv")
            try? "unix,event,protectedData,idleDisabled\n".write(to: life, atomically: true, encoding: .utf8)
            let app = UIApplication.shared
            let events: [Notification.Name] = [
                UIApplication.willResignActiveNotification, UIApplication.didEnterBackgroundNotification,
                UIApplication.willEnterForegroundNotification, UIApplication.didBecomeActiveNotification,
                UIApplication.protectedDataWillBecomeUnavailableNotification,
                UIApplication.protectedDataDidBecomeAvailableNotification
            ]
            for event in events {
                _ = NotificationCenter.default.addObserver(forName: event, object: nil, queue: .main) { note in
                    if mode == "interrupt" && note.name == UIApplication.didBecomeActiveNotification {
                        app.isIdleTimerDisabled = false
                    }
                    guard let log = try? FileHandle(forWritingTo: life) else { return }
                    log.seekToEndOfFile()
                    let row = "\(Date().timeIntervalSince1970),\(note.name.rawValue),\(app.isProtectedDataAvailable),\(app.isIdleTimerDisabled)\n"
                    try? log.write(contentsOf: Data(row.utf8))
                    try? log.close()
                }
            }
        }
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(stress ? "qa-\(mode)-memory.csv" : "qa-memory.csv")
        let header = "unix_seconds,footprint_bytes,thermal_state\n"
        guard (try? header.write(to: url, atomically: true, encoding: .utf8)) != nil,
              let file = try? FileHandle(forWritingTo: url) else { return }
        file.seekToEndOfFile()
        var samples = 0
        if mode == "load" {
            _ = NotificationCenter.default.addObserver(
                forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
            ) { _ in samples = 0 }
        }
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { timer in
            guard UIApplication.shared.applicationState == .active else { return }
            var info = task_vm_info_data_t()
            let capacity = MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size
            var count = mach_msg_type_number_t(capacity)
            let status = withUnsafeMutablePointer(to: &info) { pointer in
                pointer.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                    task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
                }
            }
            let memory = status == KERN_SUCCESS ? String(info.phys_footprint) : ""
            let line = "\(Date().timeIntervalSince1970),\(memory),\(ProcessInfo.processInfo.thermalState.rawValue)\n"
            samples += 1
            if (try? file.write(contentsOf: Data(line.utf8))) == nil || samples >= (stress ? 660 : 600) {
                timer.invalidate()
                try? file.close()
            }
        }
    }
}
