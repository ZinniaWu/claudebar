import AppKit

let app = NSApplication.shared
// NSApplication.delegate is a weak reference. Hold the AppDelegate in a
// static so it outlives this scope.
enum AppDelegateHolder {
    static let shared = AppDelegate()
}
app.delegate = AppDelegateHolder.shared
app.run()
