// display-black keeps chosen displays black while the lid is shut: it sets their gamma to zero
// and keeps them awake, so they show nothing and the Mac does not lock. With the lid shut and no
// other screen it keeps the built-in one on, its backlight down, until the battery is down to the
// percentage the file's battery line gives: macOS refuses to join an iPhone's hotspot by itself
// while locked. It locks the Mac as the lid opens or a screen the file does not list is plugged
// in. With the lid open it blacks the built-in display once nobody has touched the Mac for the
// minutes the file's idle line gives, until the next touch: apps run on, and the display sleeps and
// locks when it would have anyway. The built-in display's backlight is down meanwhile, and while
// the lid is shut. While no screen shows anything, so too with the lid shut, it hides the open
// windows, which macOS would go on drawing. The LaunchAgent local.claude.display-black runs it with
// the black-screens file beside this source.
// Build: swiftc -O -o ~/bin/display-black ~/.claude/lid-sleep/display-black.swift
//   display-black               lists the online displays as vendor:model and name
//   display-black watch <file>  keeps the displays <file> lists black while the lid is shut, and
//                               the built-in one while idle
// macOS puts a display's colours back when the process that set them exits.
import AppKit
import CoreGraphics
import Foundation
import IOKit
import IOKit.ps
import IOKit.pwr_mgt

typealias InfoDictionary = @convention(c) (CGDirectDisplayID) -> Unmanaged<CFDictionary>?
let infoSymbol = dlsym(
  dlopen("/System/Library/Frameworks/CoreDisplay.framework/CoreDisplay", RTLD_NOW),
  "CoreDisplay_DisplayCreateInfoDictionary")

func key(_ display: CGDirectDisplayID) -> String {
  String(format: "%x:%x", CGDisplayVendorNumber(display), CGDisplayModelNumber(display))
}

func name(_ display: CGDirectDisplayID) -> String {
  guard let symbol = infoSymbol,
        let info = unsafeBitCast(symbol, to: InfoDictionary.self)(display)?
          .takeRetainedValue() as? [String: Any],
        let names = info["DisplayProductName"] as? [String: String],
        let first = names["en_US"] ?? names.values.first else { return key(display) }
  return first
}

func online() -> [CGDirectDisplayID] {
  var ids = [CGDirectDisplayID](repeating: 0, count: 16)
  var count: UInt32 = 0
  CGGetOnlineDisplayList(16, &ids, &count)
  return Array(ids.prefix(Int(count)))
}

func isBlack(_ display: CGDirectDisplayID) -> Bool {
  var red = [CGGammaValue](repeating: 1, count: 256), green = red, blue = red
  var count: UInt32 = 0
  guard CGGetDisplayTransferByTable(display, 256, &red, &green, &blue, &count) == .success,
        count > 0 else { return false }
  let n = Int(count)
  return (red.prefix(n) + green.prefix(n) + blue.prefix(n)).allSatisfy { $0 == 0 }
}

let rootDomain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))

func lidShut() -> Bool {
  let state = IORegistryEntryCreateCFProperty(rootDomain, "AppleClamshellState" as CFString, nil, 0)
  return (state?.takeRetainedValue() as? Bool) ?? false
}

func screenLocked() -> Bool {
  (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool ?? false
}

let loginFramework = dlopen(
  "/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_NOW)

func askForLock() {
  guard let symbol = dlsym(loginFramework, "SACLockScreenImmediate") else { return }
  _ = unsafeBitCast(symbol, to: (@convention(c) () -> Int32).self)()
}

func sleepDisplay() {
  _ = try? Process.run(URL(fileURLWithPath: "/usr/bin/pmset"), arguments: ["displaysleepnow"])
}

// Nil on the charger.
func batteryLeft() -> Double? {
  guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
        IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? == kIOPSBatteryPowerValue
  else { return nil }
  let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] ?? []
  let battery = sources.lazy.compactMap {
    IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any]
  }.first { $0[kIOPSTypeKey] as? String == kIOPSInternalBatteryType }
  return (battery?[kIOPSCurrentCapacityKey] as? Int).map(Double.init) ?? 0
}

@objc protocol BrightnessClient {
  @objc(activateWithError:) func activate(_ error: UnsafeMutableRawPointer?) -> Bool
  @objc(setProperty:withKey:andDisplay:)
  func set(_ value: NSNumber, _ key: NSString, _ display: UInt64) -> Bool
}
let coreBrightness = dlopen(
  "/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW)

// Auto brightness takes a level a program sets for the user's wish in the light of that moment, and
// learns it. It learns nothing from this cap and goes on following its light sensor under it, so
// lifting the cap shows the level it has reached. macOS keeps the backlight at 1 nit at least.
func setCap(_ nits: Float) -> Bool {
  guard let display = online().first(where: { CGDisplayIsBuiltin($0) != 0 }),
        let type = NSClassFromString("BrightnessSystemClient") as? NSObject.Type else { return false }
  let client = unsafeBitCast(type.init(), to: BrightnessClient.self)
  return client.activate(nil)
    && client.set(NSNumber(value: nits), "DisplayBrightnessCap", UInt64(display))
}

let hidSystem = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOHIDSystem"))

func untouchedSeconds() -> Double {
  let value = IORegistryEntryCreateCFProperty(hidSystem, "HIDIdleTime" as CFString, nil, 0)
  return Double((value?.takeRetainedValue() as? UInt64) ?? 0) / 1e9
}

// A video, a call or a presentation holds the display awake, so somebody may be watching. The
// caffeinate of a working Claude session and Chrome's capture of a tab hold it with nobody there.
func watched() -> Bool {
  var holders: Unmanaged<CFDictionary>?
  guard IOPMCopyAssertionsByProcess(&holders) == kIOReturnSuccess,
        let all = holders?.takeRetainedValue() as? [AnyHashable: [[String: Any]]] else { return true }
  return all.values.joined().contains { held in
    let type = held["AssertType"] as? String ?? ""
    return (type == "PreventUserIdleDisplaySleep" || type == "NoDisplaySleepAssertion")
      && (held["AssertLevel"] as? Int ?? 255) != 0
      && held["Process Name"] as? String != "caffeinate"
      && held["AssertName"] as? String != "Capturing"
  }
}

func setting(_ word: String, _ path: String) -> Double? {
  guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
  for line in text.split(separator: "\n") {
    let words = line.split(separator: " ")
    if words.count > 1, words[0] == word, let value = Double(words[1]), value > 0 { return value }
  }
  return nil
}

func listed(_ path: String) -> Set<String> {
  guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
  return Set(text.split(separator: "\n").compactMap { line in
    let first = String(line.split(separator: " ").first ?? "")
    return first.range(of: "^[0-9a-f]+:[0-9a-f]+$", options: .regularExpression) == nil ? nil : first
  })
}

let args = Array(CommandLine.arguments.dropFirst())
let presence = "/tmp/claude-present-here"
let zero: [CGGammaValue] = [0, 0]
let stamp = DateFormatter()
stamp.dateFormat = "yyyy-MM-dd HH:mm:ss"
var listFile = ""
var blacked: [String: String] = [:]
var awake: IOPMAssertionID = 0
var tookPresence = false
var sources: [DispatchSourceProtocol] = []
let timer = DispatchSource.makeTimerSource(queue: .main)
var interval = 2.0
var blackFor = ""
var lastReturn = Date()
var wasAway = false
var lastUndone = Date.distantPast
// Nil until the first tick, which lifts a cap that a crash left behind.
var backlightDown: Bool?
var cappedAt = Date.distantPast
var liftBy = Date.distantPast
// One app per line, process id then bundle id: the one in front when the windows were hidden, then
// those hidden in the order to show them. In a file, so a restart can still show them.
let hiddenFile = NSHomeDirectory() + "/Library/Caches/local.claude.idle-hidden"
var hid = FileManager.default.fileExists(atPath: hiddenFile)
var showBy: Date?
var shutSince: Date?
var stopBy: Date?
// Since when the lid has been shut with no other screen.
var aloneSince: Date?
var owesLock = false
var lockAsked: Date?
var forcedLock = false

func pace(_ seconds: Double) {
  guard seconds != interval else { return }
  interval = seconds
  timer.schedule(deadline: .now() + seconds, repeating: seconds)
}

func log(_ text: String) {
  print(stamp.string(from: Date()), text)
  fflush(stdout)
}

// macOS answers yes to a cap whether or not it took hold, so a lift is repeated for 10 s and a cap
// every minute.
func setBacklight(down: Bool) {
  let now = Date()
  if down {
    if backlightDown == true && now.timeIntervalSince(cappedAt) < 60 { return }
  } else {
    if backlightDown != false { liftBy = now.addingTimeInterval(10) }
    if now > liftBy { return }
  }
  guard setCap(down ? 0 : 1e6) else { return }
  if down { cappedAt = now }
  if down != (backlightDown ?? false) { log(down ? "backlight down" : "backlight back up") }
  backlightDown = down
}

func line(_ app: NSRunningApplication) -> String {
  "\(app.processIdentifier) \(app.bundleIdentifier ?? "-")"
}

// The processes with a window on screen, front to back.
func windowOwners() -> [pid_t] {
  let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
    as? [[String: Any]] ?? []
  var seen: Set<pid_t> = []
  return windows.compactMap { window in
    guard window[kCGWindowLayer as String] as? Int == 0,
          let pid = window[kCGWindowOwnerPID as String] as? pid_t, seen.insert(pid).inserted else { return nil }
    return pid
  }
}

func visibleApps() -> [NSRunningApplication] {
  windowOwners().compactMap { NSRunningApplication(processIdentifier: $0) }.filter {
    $0.activationPolicy == .regular && !$0.isHidden && $0.bundleIdentifier != "com.apple.finder"
  }
}

func hideWindows() {
  hid = true
  let apps = visibleApps()
  guard !apps.isEmpty else { return }
  let front = NSWorkspace.shared.frontmostApplication.map(line) ?? "0 -"
  // macOS keeps the first app shown on top of those shown after it.
  let text = ([front] + (apps.prefix(1) + apps.dropFirst().reversed()).map(line)).joined(separator: "\n")
  guard (try? text.write(toFile: hiddenFile, atomically: true, encoding: .utf8)) != nil else { return }
  for app in apps { app.hide() }
  log("no screen shows anything, hid " + apps.compactMap(\.localizedName).joined(separator: ", "))
}

// True once every hidden app shows again and the one that was in front is back there. An app's
// windows come up on top whenever it gets to it, so each is waited for to keep them in order.
func showWindows() -> Bool {
  if screenLocked() { return false }
  let text = (try? String(contentsOfFile: hiddenFile, encoding: .utf8)) ?? ""
  let apps = text.split(separator: "\n").map { entry -> NSRunningApplication? in
    guard let pid = entry.split(separator: " ").first.flatMap({ pid_t($0) }),
          let app = NSRunningApplication(processIdentifier: pid), line(app) == entry else { return nil }
    return app
  }
  if showBy == nil { showBy = Date().addingTimeInterval(10) }
  var late = false
  for app in apps.dropFirst().compactMap({ $0 }) where app.isHidden {
    app.unhide()
    let by = Date().addingTimeInterval(0.15)
    while !windowOwners().contains(app.processIdentifier) && Date() < by { usleep(5000) }
    if Date() >= by { late = true }
  }
  if late && Date() < showBy! { return false }
  // Hiding the app in front gives the front to Finder; one picked since keeps it.
  let current = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
  if let front = apps.first ?? nil, current == "com.apple.finder" || current == "com.apple.loginwindow" {
    front.activate()
  }
  try? FileManager.default.removeItem(atPath: hiddenFile)
  showBy = nil
  hid = false
  if !text.isEmpty { log("showed the hidden windows again") }
  return true
}

// Windows on another screen that is lit stay, since somebody may be looking at it. With the lid
// shut a touch, such as one from a remote desktop, shows them until the idle minutes have passed.
func updateWindows() {
  let shut = lidShut()
  if lockAsked != nil { return }
  if !shut { shutSince = nil } else if shutSince == nil { shutSince = Date() }
  let lit = online().contains {
    CGDisplayIsBuiltin($0) == 0 && CGDisplayIsAsleep($0) == 0 && blacked[key($0)] == nil
  }
  let untouched = untouchedSeconds()
  let unused = shutSince.map { since in
    untouched > Date().timeIntervalSince(since) - 2
      || setting("idle", listFile).map { untouched >= $0 * 60 } ?? false
  } ?? (blackFor == "idle")
  if unused && !lit {
    showBy = nil
    if !hid { hideWindows() }
  } else if hid && !showWindows() {
    pace(!screenLocked() ? 0.2 : Date() > liftBy ? 2 : 0.5)
  }
}

// Called on every tick until the lock is there. When none has come after 2 s it puts the display to
// sleep, which locks the Mac too.
func lock() {
  let now = Date()
  guard let asked = lockAsked else {
    lockAsked = now
    return askForLock()
  }
  let waited = now.timeIntervalSince(asked)
  if screenLocked() {
    log(String(format: "locked %.2f s after the lid opened or a screen was plugged in", waited))
  } else if waited < 2 {
    return
  } else if !forcedLock {
    forcedLock = true
    lockAsked = now
    log("no lock after 2 s, putting the display to sleep")
    return sleepDisplay()
  } else {
    log("the Mac did not lock")
  }
  owesLock = false
  forcedLock = false
  lockAsked = nil
}

func restoreColours(_ why: String) {
  guard !blacked.isEmpty else { return }
  CGDisplayRestoreColorSyncSettings()
  log("\(why), colours back on " + blacked.values.sorted().joined(separator: ", "))
  blacked = [:]
}

func restore(_ why: String) {
  blackFor = ""
  restoreColours(why)
  if awake != 0 { IOPMAssertionRelease(awake); awake = 0 }
  if tookPresence {
    if !screenLocked() && !owesLock { FileManager.default.createFile(atPath: presence, contents: nil) }
    tookPresence = false
  }
}

// Removing the presence file tells ~/.claude/presence/share-presence.sh that nobody is at this Mac,
// so Claude's pushes go to the phone. With the lid shut that is at once. With it open it is after
// the minutes the file's left line gives, more than the idle line's, since a user who reads or steps
// away for a moment is still there. The lock listener only rewrites the file as the screen locks or
// unlocks.
func update() {
  let shut = lidShut()
  let wanted = listed(listFile)
  let lowest = setting("battery", listFile)
  let others = online().filter { CGDisplayIsBuiltin($0) == 0 }
  let alone = shut && others.isEmpty
  // An external screen can be offline for a moment as the lid shuts, which is no reason to lock.
  if let since = aloneSince, Date().timeIntervalSince(since) >= 2, lockAsked == nil {
    owesLock = lowest != nil && !screenLocked()
  }
  if !alone { aloneSince = nil } else if aloneSince == nil { aloneSince = Date() }
  let seen = !shut || others.contains { !wanted.contains(key($0)) }
  if lockAsked != nil || (owesLock && seen) { lock() }
  // Opening the lid, a display wake and an unlock by fingerprint or watch touch no key or trackpad,
  // so each counts as a touch.
  let away = shut || screenLocked() || online().allSatisfy { CGDisplayIsAsleep($0) != 0 }
  if wasAway && !away {
    lastReturn = Date()
    liftBy = lastReturn.addingTimeInterval(10)
  }
  wasAway = away
  let quiet = min(untouchedSeconds(), Date().timeIntervalSince(lastReturn))
  let idle = !shut && setting("idle", listFile).map { quiet >= $0 * 60 } ?? false
    && (blackFor == "idle" || (!away && !watched()))
  setBacklight(down: shut || idle || lockAsked != nil)
  let mode = shut ? "lid shut" : idle ? "idle" : ""
  if mode != blackFor && blackFor != "" {
    restore(shut ? "lid shut" : blackFor == "idle" ? "touched" : "lid open")
  }
  let targets = online().filter { shut ? wanted.contains(key($0)) : idle && CGDisplayIsBuiltin($0) != 0 }
  pace(lockAsked != nil ? 0.05 : idle ? 0.2 : targets.isEmpty && Date() > liftBy ? 2 : 0.5)
  if targets.isEmpty && !alone { return restore(shut ? "screen gone" : "lid open") }
  if targets.isEmpty { restoreColours("screen gone") }
  blackFor = mode
  let charged = lowest.map { (batteryLeft() ?? 100) > $0 } ?? false
  let hold = shut && (!targets.isEmpty || (charged && !screenLocked()))
  if hold && awake == 0 {
    IOPMAssertionCreateWithName(
      kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
      "display-black keeps a black screen awake so the Mac does not lock" as CFString, &awake)
    if alone { log("lid shut, display kept on and dimmed so the Mac can join the hotspot") }
  } else if !hold && awake != 0 {
    IOPMAssertionRelease(awake)
    awake = 0
    log(screenLocked() ? "locked, display no longer kept on" : "battery low, display no longer kept on")
  }
  let left = shut || setting("left", listFile).map { quiet >= $0 * 60 } ?? true
  if left && !tookPresence {
    try? FileManager.default.removeItem(atPath: presence)
    tookPresence = true
  }
  // macOS can put a display's colour profile back when the displays change, as when the lid shuts,
  // so every tick sets the table again.
  for display in targets {
    let undone = blacked[key(display)] != nil && !isBlack(display)
    guard CGSetDisplayTransferByTable(display, 2, zero, zero, zero) == .success else { continue }
    if undone && Date().timeIntervalSince(lastUndone) > 60 {
      lastUndone = Date()
      log("colours came back on \(name(display)), blacked again")
    }
    if blacked[key(display)] == nil {
      blacked[key(display)] = name(display)
      log((idle ? "untouched for \(Int(quiet)) s" : "lid shut") + ", \(name(display)) blacked out")
    }
  }
}

func tick() {
  if let by = stopBy {
    if hid && !showWindows() && Date() < by { return pace(0.1) }
    exit(0)
  }
  update()
  updateWindows()
}

switch args.first {
case nil:
  for display in online() {
    print(key(display), name(display) + (isBlack(display) ? " (black)" : ""))
  }
case "watch" where args.count == 2:
  listFile = args[1]
  for number in [SIGTERM, SIGINT] {
    signal(number, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
    source.setEventHandler {
      restore("stopped")
      setBacklight(down: false)
      stopBy = Date().addingTimeInterval(2)
      tick()
    }
    source.resume()
    sources.append(source)
  }
  let port = IONotificationPortCreate(kIOMainPortDefault)
  IONotificationPortSetDispatchQueue(port, .main)
  var notifier: io_object_t = 0
  IOServiceAddInterestNotification(port, rootDomain, "IOGeneralInterest", { _, _, _, _ in
    tick()
  }, nil, &notifier)
  CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
    if !flags.contains(.beginConfigurationFlag) { DispatchQueue.main.async { tick() } }
  }, nil)
  DistributedNotificationCenter.default().addObserver(
    forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in tick() }
  timer.schedule(deadline: .now(), repeating: interval)
  timer.setEventHandler { tick() }
  timer.resume()
  CFRunLoopRun()
default:
  FileHandle.standardError.write("usage: display-black [watch <file>]\n".data(using: .utf8)!)
  exit(2)
}
