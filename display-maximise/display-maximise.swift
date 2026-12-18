// Maximises again, when a display is connected, each window that was maximised before it: a standard
// window that is not minimised or in full screen and filled the visible part of its screen fills the
// visible part of the screen it is now on, menu bar and Dock left out, and every other window stays as
// it is. A window whose app will not let it reach that size is centred there instead. After the window
// server reports the new display, macOS goes on rearranging screens and windows for a moment, so it
// waits until the displays have been quiet for 3 s. A built-in display coming back as the lid opens
// does not count. The LaunchAgent that install.sh writes runs it at login and keeps it running,
// logging each run to ~/Library/Logs/display-maximise.log.
//
// It reads every 2 s from the window server which windows fill their screen. A frame that changes
// while the displays change, and for 5 s after, is macOS moving the window, so the window stays as
// maximised or not as it was before.
//
// An app that quits while all its windows fill their screen is kept by its bundle identifier in
// ~/.local/state/display-maximise/fill-on-reopen, and when it opens again its windows fill their screen
// once they have stopped moving. Firefox reopened by away-apps comes back 40 points right of and below
// where it was, while Chrome, Signal and Slack come back as they were.
//
// Moving other apps' windows needs Accessibility permission, which it checks, asks for and logs at
// start, since a grant made while it runs did not reach the Dock gap job until a restart; install.sh
// says how a rebuild keeps it.

import AppKit
import ApplicationServices

let stampFormat = DateFormatter()
stampFormat.dateFormat = "yyyy-MM-dd HH:mm:ss"
func log(_ message: String) {
  print("\(stampFormat.string(from: Date())) \(message)")
  fflush(stdout)
}

let settleSeconds = 3.0
let lookSeconds = 2.0
let rearrangeSeconds = 5.0
// Terminal stops a few points short by its character grid, and the Dock gap that dock-gap-fix works
// around leaves a window maximised during it 90 points short at the bottom.
let edgeSlack: CGFloat = 20
let bottomSlack: CGFloat = 100

typealias WindowNumber = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError
func loadWindowNumber() -> WindowNumber? {
  let appServices = "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices"
  guard let handle = dlopen(appServices, RTLD_NOW), let pointer = dlsym(handle, "_AXUIElementGetWindow")
  else { return nil }
  return unsafeBitCast(pointer, to: WindowNumber.self)
}
let windowNumber = loadWindowNumber()

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
  var value: CFTypeRef?
  return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

func frame(of window: AXUIElement) -> CGRect? {
  var origin = CGPoint.zero
  var size = CGSize.zero
  guard let position = attribute(window, kAXPositionAttribute), let extent = attribute(window, kAXSizeAttribute),
    AXValueGetValue(position as! AXValue, .cgPoint, &origin),
    AXValueGetValue(extent as! AXValue, .cgSize, &size)
  else { return nil }
  return CGRect(origin: origin, size: size)
}

@discardableResult
func move(_ window: AXUIElement, to origin: CGPoint) -> AXError {
  var origin = origin
  guard let value = AXValueCreate(.cgPoint, &origin) else { return .failure }
  return AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value)
}

@discardableResult
func resize(_ window: AXUIElement, to size: CGSize) -> AXError {
  var size = size
  guard let value = AXValueCreate(.cgSize, &size) else { return .failure }
  return AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value)
}

// NSScreen frames start at the bottom left of the menu bar screen, accessibility frames at its top left.
func screens() -> [(whole: CGRect, visible: CGRect)] {
  guard let menuBarScreen = NSScreen.screens.first else { return [] }
  let height = menuBarScreen.frame.height
  func flip(_ rect: CGRect) -> CGRect {
    CGRect(x: rect.minX, y: height - rect.maxY, width: rect.width, height: rect.height)
  }
  return NSScreen.screens.map { (flip($0.frame), flip($0.visibleFrame)) }
}

func displayBounds() -> [CGRect] {
  var displays = [CGDirectDisplayID](repeating: 0, count: 16)
  var count: UInt32 = 0
  guard CGGetActiveDisplayList(16, &displays, &count) == .success else { return [] }
  return displays.prefix(Int(count)).map { CGDisplayBounds($0) }
}

func overlap(_ a: CGRect, _ b: CGRect) -> CGFloat {
  let shared = a.intersection(b)
  return shared.isNull ? 0 : shared.width * shared.height
}

func fills(_ frame: CGRect, _ layout: [(whole: CGRect, visible: CGRect)]) -> Bool {
  guard let screen = layout.max(by: { overlap(frame, $0.whole) < overlap(frame, $1.whole) }),
    overlap(frame, screen.whole) > 0
  else { return false }
  let visible = screen.visible
  return frame.minX <= visible.minX + edgeSlack && frame.maxX >= visible.maxX - edgeSlack
    && frame.minY <= visible.minY + edgeSlack && frame.maxY >= visible.maxY - bottomSlack
}

struct Seen {
  var frame: CGRect
  var maximised: Bool
  var pid: pid_t
  var onscreen: Bool
}
var seen: [CGWindowID: Seen] = [:]
var appFills: [pid_t: Bool] = [:]
var lastDisplays = displayBounds()
var rearrangingUntil = Date.distantPast
var pending: DispatchWorkItem?

func lookAtWindows() {
  let displays = displayBounds()
  if displays != lastDisplays {
    lastDisplays = displays
    rearrangingUntil = Date() + rearrangeSeconds
  }
  let rearranging = pending != nil || Date() < rearrangingUntil
  let layout = screens()
  guard let windows = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID)
    as? [[String: Any]]
  else { return }
  var now: [CGWindowID: Seen] = [:]
  for info in windows {
    guard info[kCGWindowLayer as String] as? Int == 0,
      let number = info[kCGWindowNumber as String] as? CGWindowID,
      let pid = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
      let bounds = info[kCGWindowBounds as String] as? NSDictionary,
      let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary)
    else { continue }
    let onscreen = info[kCGWindowIsOnscreen as String] as? Bool ?? false
    if let before = seen[number], rearranging || before.frame == frame {
      now[number] = Seen(frame: frame, maximised: before.maximised, pid: pid, onscreen: onscreen)
    } else if !rearranging {
      now[number] = Seen(frame: frame, maximised: fills(frame, layout), pid: pid, onscreen: onscreen)
    }
  }
  seen = now
  // An app whose windows are all off screen, such as one closing its windows as it quits, keeps the
  // state it had while they showed.
  var shown: [pid_t: [Bool]] = [:]
  for window in now.values where window.onscreen {
    shown[window.pid, default: []].append(window.maximised)
  }
  for (pid, maximised) in shown {
    appFills[pid] = !maximised.contains(false)
  }
}

func isOrdinary(_ window: AXUIElement) -> Bool {
  attribute(window, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole
    && attribute(window, kAXMinimizedAttribute) as? Bool != true
    && attribute(window, "AXFullScreen") as? Bool != true
}

func wasMaximised(_ window: AXUIElement) -> Bool {
  var number: CGWindowID = 0
  guard let windowNumber, windowNumber(window, &number) == .success else { return false }
  return seen[number]?.maximised == true
}

func maximise(_ window: AXUIElement, on screens: [(whole: CGRect, visible: CGRect)]) -> AXError? {
  guard let current = frame(of: window) else { return nil }
  var settable: DarwinBoolean = false
  guard AXUIElementIsAttributeSettable(window, kAXSizeAttribute as CFString, &settable) == .success,
    settable.boolValue
  else { return nil }
  guard let best = screens.max(by: { overlap(current, $0.whole) < overlap(current, $1.whole) }) else { return nil }
  let target = overlap(current, best.whole) > 0 ? best.visible : screens[0].visible
  guard abs(current.minX - target.minX) > 1 || abs(current.minY - target.minY) > 1
    || abs(current.width - target.width) > 1 || abs(current.height - target.height) > 1
  else { return nil }
  #if DRY_RUN
  let title = attribute(window, kAXTitleAttribute) as? String ?? ""
  log("would maximise \"\(title)\" from \(current) to \(target)")
  return .success
  #else
  resize(window, to: target.size)
  move(window, to: target.origin)
  let result = resize(window, to: target.size)
  if let now = frame(of: window), abs(now.width - target.width) > 1 || abs(now.height - target.height) > 1 {
    move(window, to: CGPoint(x: target.midX - now.width / 2, y: max(target.minY, target.midY - now.height / 2)))
  }
  return result
  #endif
}

func maximiseAll() {
  defer { rearrangingUntil = Date() + rearrangeSeconds }
  guard AXIsProcessTrusted() else {
    log("no Accessibility permission, left the windows as they were")
    return
  }
  let layout = screens()
  guard !layout.isEmpty else { return }
  var maximised = 0
  var apps = 0
  var left = 0
  var leftApps: [String] = []
  let me = ProcessInfo.processInfo.processIdentifier
  for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular && app.processIdentifier != me {
    let element = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(element, 1)
    guard let windows = attribute(element, kAXWindowsAttribute) as? [AXUIElement] else { continue }
    let name = app.localizedName ?? "pid \(app.processIdentifier)"
    var countedApp = false
    for window in windows where isOrdinary(window) {
      guard wasMaximised(window) else {
        left += 1
        if !leftApps.contains(name) { leftApps.append(name) }
        continue
      }
      guard let result = maximise(window, on: layout) else { continue }
      guard result == .success else {
        log("could not maximise a window of \(name), AX error \(result.rawValue)")
        continue
      }
      maximised += 1
      if !countedApp { apps += 1; countedApp = true }
    }
  }
  let leftNote = left == 0 ? "" : ", left \(left) not maximised before (\(leftApps.joined(separator: ", ")))"
  log("maximised \(maximised) windows in \(apps) apps\(leftNote)")
}

let reopenLookSeconds = 0.5
let reopenSettleSeconds = 1.5
let reopenKeepSeconds = 5.0
let reopenGiveUpSeconds = 60.0
let reopenTries = 3
let stateDirectory = FileManager.default.homeDirectoryForCurrentUser
  .appendingPathComponent(".local/state/display-maximise")
let reopenFile = stateDirectory.appendingPathComponent("fill-on-reopen")
var fillOnReopen = Set(
  ((try? String(contentsOf: reopenFile, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init))

func appQuit(_ app: NSRunningApplication) {
  defer { appFills[app.processIdentifier] = nil }
  guard app.activationPolicy == .regular, let id = app.bundleIdentifier,
    let filled = appFills[app.processIdentifier]
  else { return }
  let changed = filled ? fillOnReopen.insert(id).inserted : fillOnReopen.remove(id) != nil
  guard changed else { return }
  try? FileManager.default.createDirectory(at: stateDirectory, withIntermediateDirectories: true)
  try? (fillOnReopen.sorted().joined(separator: "\n") + "\n").write(to: reopenFile, atomically: true, encoding: .utf8)
}

func ordinaryWindows(of app: NSRunningApplication) -> [AXUIElement] {
  let element = AXUIElementCreateApplication(app.processIdentifier)
  AXUIElementSetMessagingTimeout(element, 1)
  return (attribute(element, kAXWindowsAttribute) as? [AXUIElement] ?? []).filter(isOrdinary)
}

// Fills the reopened app's windows once their frames hold still, and again if the app moves them back
// within reopenKeepSeconds, at most reopenTries times. An app opened hidden, of which no window has
// been seen yet, is looked at only once it shows: a hidden Firefox lists no window.
func fillWhenSettled(_ app: NSRunningApplication) {
  let name = app.localizedName ?? app.bundleIdentifier ?? "pid \(app.processIdentifier)"
  guard AXIsProcessTrusted() else {
    log("\(name) opened again, no Accessibility permission to fill its windows")
    return
  }
  var started = Date()
  var lastFrames: [CGRect] = []
  var stableSince = Date()
  var filled = 0
  var tries = 0
  Timer.scheduledTimer(withTimeInterval: reopenLookSeconds, repeats: true) { timer in
    func finish(_ outcome: String) {
      timer.invalidate()
      log("\(name) opened again, \(outcome)")
    }
    if app.isTerminated { return timer.invalidate() }
    if app.isHidden && lastFrames.isEmpty {
      started = Date()
      return
    }
    let windows = ordinaryWindows(of: app)
    let frames = windows.compactMap { frame(of: $0) }
    guard Date().timeIntervalSince(started) < reopenGiveUpSeconds else {
      return finish(frames.isEmpty ? "no window within \(Int(reopenGiveUpSeconds)) s" : "filled \(filled) windows")
    }
    guard !frames.isEmpty else { return }
    if frames != lastFrames {
      lastFrames = frames
      stableSince = Date()
      return
    }
    let still = Date().timeIntervalSince(stableSince)
    guard still >= reopenSettleSeconds else { return }
    if tries < reopenTries {
      let layout = screens()
      var moved = 0
      for window in windows {
        guard let result = maximise(window, on: layout) else { continue }
        if result == .success { moved += 1 } else { log("could not fill a window of \(name), AX error \(result.rawValue)") }
      }
      if moved > 0 {
        tries += 1
        filled += moved
        lastFrames = []
        return
      }
    }
    if still >= reopenKeepSeconds {
      finish(filled == 0 ? "its windows already filled the screen" : "filled \(filled) windows")
    }
  }
}

var displayAdded = false

func displaysChanged(_ display: CGDirectDisplayID, _ flags: CGDisplayChangeSummaryFlags) {
  rearrangingUntil = Date() + rearrangeSeconds
  guard !flags.contains(.beginConfigurationFlag) else { return }
  if flags.contains(.addFlag), CGDisplayIsBuiltin(display) == 0 {
    displayAdded = true
    let size = CGDisplayBounds(display).size
    log("display \(display) connected, \(Int(size.width))x\(Int(size.height)) points")
  }
  guard displayAdded else { return }
  pending?.cancel()
  let work = DispatchWorkItem {
    displayAdded = false
    pending = nil
    maximiseAll()
  }
  pending = work
  DispatchQueue.main.asyncAfter(deadline: .now() + settleSeconds, execute: work)
}

guard windowNumber != nil else {
  log("_AXUIElementGetWindow is missing after a macOS update, stopping")
  exit(0)
}
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
lookAtWindows()
#if MAXIMISE_ONCE
maximiseAll()
#else
let promptOption = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
log(AXIsProcessTrustedWithOptions([promptOption: true] as CFDictionary)
  ? "started, has Accessibility permission"
  : "started, asked for Accessibility permission, needed to move other apps' windows")
let registered = CGDisplayRegisterReconfigurationCallback({ display, flags, _ in displaysChanged(display, flags) }, nil)
guard registered == .success else {
  log("could not watch displays, CGError \(registered.rawValue)")
  exit(1)
}
let looking = Timer.scheduledTimer(withTimeInterval: lookSeconds, repeats: true) { _ in lookAtWindows() }
looking.tolerance = 0.5
let workspace = NSWorkspace.shared.notificationCenter
workspace.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) {
  if let quit = $0.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication { appQuit(quit) }
}
workspace.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) {
  guard let opened = $0.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
    let id = opened.bundleIdentifier, fillOnReopen.contains(id)
  else { return }
  fillWhenSettled(opened)
}
app.run()
#endif
