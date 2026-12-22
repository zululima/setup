// Closes the Claude app's "Claude archived" banners on macOS and no other notification.
// Built and started at login by install.sh. Needs permission to control Notification Center, which it
// asks for at start.
// Usage: close-archive-banners [app name shown on the banner, "Claude" when left out]
import AppKit
import ApplicationServices

let sender = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Claude"
let notificationCenter = "com.apple.notificationcenterui"

func log(_ text: String) {
    print("\(Date().formatted(.iso8601)) \(text)")
    fflush(stdout)
}

func attribute<T>(_ element: AXUIElement, _ name: String) -> T? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
    return value as? T
}

func children(_ element: AXUIElement) -> [AXUIElement] {
    attribute(element, kAXChildrenAttribute) ?? []
}

func isArchiveBanner(_ element: AXUIElement) -> Bool {
    guard let description: String = attribute(element, kAXDescriptionAttribute),
        description.hasPrefix("\(sender), ")
    else { return false }
    let title = children(element).first {
        (attribute($0, kAXIdentifierAttribute) as String?) == "title"
    }
    guard let title, let text: String = attribute(title, kAXValueAttribute) else { return false }
    return text.hasPrefix("Claude archived: ") || text == "Claude archived a session"
}

// A stack of banners has "Clear All" in place of "Close", so a stack is never closed.
func close(_ element: AXUIElement) {
    var names: CFArray?
    AXUIElementCopyActionNames(element, &names)
    guard let action = (names as? [String])?.first(where: { $0.hasPrefix("Name:Close\n") || $0 == "Close" })
    else { return log("an archive banner had no Close action") }
    let result = AXUIElementPerformAction(element, action as CFString)
    log(result == .success ? "closed an archive banner" : "Close failed with \(result.rawValue)")
}

func scan(_ element: AXUIElement) {
    if isArchiveBanner(element) { return close(element) }
    children(element).forEach(scan)
}

// macOS 27.3 and later can allow a program to control chosen apps only.
var permission: [String: Any] = [:]
if #available(macOS 27.3, *) {
    permission[kAXTrustedCheckOptionTargetBundleIdentifier as String] = notificationCenter
}
let ask = permission.merging([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]) { $1 }

guard AXIsProcessTrustedWithOptions(ask as CFDictionary) else {
    log("waiting for permission to control Notification Center")
    while !AXIsProcessTrustedWithOptions(permission as CFDictionary) { sleep(5) }
    log("permission granted, restarting")
    exit(1)
}

guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: notificationCenter).first
else {
    log("Notification Center is not running")
    exit(1)
}

let center = AXUIElementCreateApplication(app.processIdentifier)

// The banner's text can arrive after its window does, so each event is followed by a few more looks.
func scanSoon() {
    for delay in [0, 0.05, 0.15, 0.4, 1] {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            (attribute(center, kAXWindowsAttribute) as [AXUIElement]?)?.forEach(scan)
        }
    }
}

var observer: AXObserver?
AXObserverCreate(app.processIdentifier, { _, _, _, _ in scanSoon() }, &observer)
guard let observer else {
    log("could not watch Notification Center")
    exit(1)
}
for event in [kAXWindowCreatedNotification, kAXCreatedNotification, kAXLayoutChangedNotification] {
    AXObserverAddNotification(observer, center, event as CFString, nil)
}
CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)

let exitWatch = DispatchSource.makeProcessSource(
    identifier: app.processIdentifier, eventMask: .exit, queue: .main)
exitWatch.setEventHandler {
    log("Notification Center quit, restarting")
    exit(1)
}
exitWatch.resume()

log("watching for archive banners from \(sender)")
scanSoon()
CFRunLoopRun()
