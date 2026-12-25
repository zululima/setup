// Closes the Claude app's banners for a session archived or moved to top level on macOS, and no
// other notification.
// Built and started at login by install.sh. Needs Accessibility, which it asks for at start.
// Usage: close-archive-banners [app name shown on the banner, "Claude" when left out]
import AppKit
import ApplicationServices

let sender = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Claude"
let notificationCenter = "com.apple.notificationcenterui"
let titlesWithSession = ["Claude archived: ", "Claude moved to top level: "]
let titlesWithout = ["Claude archived a session", "Claude moved a session to top level"]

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

func unwantedTitle(_ element: AXUIElement) -> String? {
    guard let description: String = attribute(element, kAXDescriptionAttribute),
        description.hasPrefix("\(sender), ")
    else { return nil }
    let title = children(element).first {
        (attribute($0, kAXIdentifierAttribute) as String?) == "title"
    }
    guard let title, let text: String = attribute(title, kAXValueAttribute) else { return nil }
    return titlesWithSession.contains(where: text.hasPrefix) || titlesWithout.contains(text) ? text : nil
}

// A stack of banners has "Clear All" in place of "Close", so a stack is never closed.
func close(_ element: AXUIElement, _ title: String) {
    var names: CFArray?
    AXUIElementCopyActionNames(element, &names)
    let actions = names as? [String] ?? []
    guard let action = actions.first(where: { $0.hasPrefix("Name:Close\n") || $0 == "Close" }) else {
        if !actions.contains(where: { $0.contains("Clear All") }) { log("no Close action on: \(title)") }
        return
    }
    let result = AXUIElementPerformAction(element, action as CFString)
    log(result == .success ? "closed: \(title)" : "Close failed with \(result.rawValue) on: \(title)")
}

// Behind the lock screen macOS 27.3 gives no banner to read: the only window it lists there is
// Notification Center itself, which is also its own child. So each element is read once, and no
// deeper than 12 levels, twice as deep as a banner sits.
func scan(_ window: AXUIElement) {
    var seen = Set<AXUIElement>()
    var level = [window]
    for _ in 0..<12 {
        level = level.flatMap { element -> [AXUIElement] in
            guard seen.insert(element).inserted else { return [] }
            guard let title = unwantedTitle(element) else { return children(element) }
            close(element, title)
            return []
        }
    }
}

// Access to Notification Center alone, which macOS 27.3 lets a user pick, is refused when it is used.
guard AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
else {
    log("waiting for Accessibility for the whole Mac in System Settings > Privacy & Security")
    while !AXIsProcessTrusted() { sleep(5) }
    log("Accessibility granted, restarting")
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

log("watching for archive and top level banners from \(sender)")
scanSoon()
CFRunLoopRun()
