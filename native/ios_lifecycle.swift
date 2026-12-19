import UIKit

// Process-local marker survives a render pause without changing user settings.
@_cdecl("city_watch_lifecycle")
public func cityWatchLifecycle() {
    DispatchQueue.main.async {
        _ = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main
        ) { _ in
            setenv("CITY_IOS_RESUME", UUID().uuidString, 1)
        }
    }
}
