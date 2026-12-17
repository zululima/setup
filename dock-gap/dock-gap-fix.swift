// Works around a macOS 27 bug: with the Dock set to hide automatically, the window server can keep
// the Dock's space reserved after the Dock has hidden, so maximized windows stop that far above the
// screen's edge. Restarts of the Dock and WindowManager clear it only some of the time, often after
// several, and a change of the Dock's size or edge can leave it held for hours. Every 5 s this
// reads the Dock's rectangle from the window server, and when auto-hide is on and the rectangle has
// kept a size for two readings in a row, it sets that rectangle to zero height at the screen's
// edge, as the Dock itself does when it hides, and restarts the Dock, at most once a minute, so
// WindowManager and running apps take the new height too. If the space is still held it nudges
// the Dock's size, puts it back and sets auto-hide on again, then restarts the Dock, waits, and
// restarts WindowManager if it is still held then, logging each step; launchd starts both again.
// After three rounds of restarts that leave it stuck it only resets and nudges until the space
// clears. The LaunchAgent that install.sh writes runs it at login and keeps it running.
//
// Once the space clears, maximized windows can stay short, Claude's every time and Slack's on
// 2026-12-02, so it grows each window whose bottom edge sits where the reserved space began. That
// needs Accessibility permission, which it checks, asks for and logs at start, since a grant made
// while it runs did not reach it; install.sh says how a rebuild keeps it.
//
// Both reads are private functions. When one is missing after a macOS update it logs that and exits
// 0, which stops the agent until install.sh runs again. The reset's two and the nudge's three are
// private too, and without them it skips that step.

import AppKit
import ApplicationServices
import CoreGraphics
import Darwin
import Foundation

let stampFormat = DateFormatter()
stampFormat.dateFormat = "yyyy-MM-dd HH:mm:ss"
func log(_ message: String) {
  print("\(stampFormat.string(from: Date())) \(message)")
  fflush(stdout)
}

func symbol<T>(_ library: String, _ name: String, as type: T.Type) -> T? {
  guard let handle = dlopen(library, RTLD_NOW), let pointer = dlsym(handle, name) else { return nil }
  return unsafeBitCast(pointer, to: type)
}

typealias MainConnection = @convention(c) () -> Int32
typealias DockRect = @convention(c) (Int32, UnsafeMutablePointer<CGRect>, UnsafeMutablePointer<Int32>) -> Int32
typealias AutoHideEnabled = @convention(c) () -> Bool
typealias TileSize = @convention(c) () -> Float
typealias SetTileSize = @convention(c) (Float) -> Void
typealias SetAutoHide = @convention(c) (Bool) -> Void
typealias DockRectAndEdge = @convention(c) (
  Int32, UnsafeMutablePointer<CGRect>, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>
) -> Int32
typealias SetDockRectAndEdge = @convention(c) (Int32, CGRect, Int32, Int32) -> Int32

let skyLight = "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"
let appServices = "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices"
guard let mainConnection = symbol(skyLight, "SLSMainConnectionID", as: MainConnection.self),
  let dockRect = symbol(skyLight, "SLSGetDockRectWithReason", as: DockRect.self),
  let autoHideEnabled = symbol(appServices, "CoreDockGetAutoHideEnabled", as: AutoHideEnabled.self)
else {
  log("a private function is missing after a macOS update, stopping")
  exit(0)
}
let tileSize = symbol(appServices, "CoreDockGetTileSize", as: TileSize.self)
let setTileSize = symbol(appServices, "CoreDockSetTileSize", as: SetTileSize.self)
let setAutoHide = symbol(appServices, "CoreDockSetAutoHideEnabled", as: SetAutoHide.self)
let dockRectAndEdge = symbol(skyLight, "SLSGetDockRectWithOrientation", as: DockRectAndEdge.self)
let setDockRectAndEdge = symbol(skyLight, "SLSSetDockRectWithOrientation", as: SetDockRectAndEdge.self)

#if FORCE_STUCK
let interval: UInt32 = 1
let dockSettleSeconds: UInt32 = 2
#else
let interval: UInt32 = 5
let dockSettleSeconds: UInt32 = 45
#endif
let readingsBeforeRestart = 2
let restartsBeforeGivingUp = 3
let connection = mainConnection()

func restart(_ process: String) {
  let killall = Process()
  killall.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
  killall.arguments = [process]
  do {
    try killall.run()
    killall.waitUntilExit()
  } catch {
    log("killall \(process) failed: \(error)")
  }
}

func readDockRect() -> (error: Int32, rect: CGRect) {
  var rect = CGRect.zero
  var reason: Int32 = 0
  let error = dockRect(connection, &rect, &reason)
  return (error, rect)
}

func reservedDockSpace() -> CGRect? {
  let (error, rect) = readDockRect()
  guard error == 0, rect.width > 1, rect.height > 1 else { return nil }
  return rect
}

let bottomEdge: Int32 = 2

func resetDockRect() -> Bool {
  guard let dockRectAndEdge, let setDockRectAndEdge else { return false }
  var rect = CGRect.zero
  var reason: Int32 = 0
  var edge: Int32 = 0
  guard dockRectAndEdge(connection, &rect, &reason, &edge) == 0, edge == bottomEdge, rect.height > 1
  else { return false }
  let hidden = CGRect(x: rect.minX, y: rect.maxY, width: rect.width, height: 0)
  guard setDockRectAndEdge(connection, hidden, reason, edge) == 0 else { return false }
  sleep(1)
  return reservedDockSpace() == nil
}

func nudgeDockSize() -> Bool {
  guard let tileSize, let setTileSize, let setAutoHide else { return false }
  let size = tileSize()
  setTileSize(size > 0.5 ? size - 0.02 : size + 0.02)
  usleep(800_000)
  setTileSize(size)
  // A size change shows the Dock and pauses auto-hide until auto-hide is set again.
  setAutoHide(true)
  sleep(2)
  return reservedDockSpace() == nil
}

func frame(of window: AXUIElement) -> CGRect? {
  var positionRef: CFTypeRef?
  var sizeRef: CFTypeRef?
  var origin = CGPoint.zero
  var size = CGSize.zero
  guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &positionRef) == .success,
    AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef) == .success,
    let positionRef, let sizeRef,
    AXValueGetValue(positionRef as! AXValue, .cgPoint, &origin),
    AXValueGetValue(sizeRef as! AXValue, .cgSize, &size)
  else { return nil }
  return CGRect(origin: origin, size: size)
}

func growShortWindows(reservedHeight: CGFloat) {
  guard AXIsProcessTrusted() else {
    log("no Accessibility permission, left the short windows short")
    return
  }
  let screen = CGDisplayBounds(CGMainDisplayID())
  let shortBottom = screen.maxY - reservedHeight
  func isShort(_ frame: CGRect) -> Bool {
    abs(frame.minX - screen.minX) < 1 && abs(frame.width - screen.width) < 1
      && abs(frame.maxY - shortBottom) < 2
  }
  var owners: [pid_t: String] = [:]
  let listed = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
  for info in listed where (info[kCGWindowLayer as String] as? NSNumber)?.intValue == 0 {
    guard let pid = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
      let bounds = info[kCGWindowBounds as String] as? NSDictionary,
      let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary), isShort(rect)
    else { continue }
    owners[pid] = info[kCGWindowOwnerName as String] as? String ?? "pid \(pid)"
  }
  for (pid, name) in owners {
    var windowsRef: CFTypeRef?
    let element = AXUIElementCreateApplication(pid)
    guard AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &windowsRef) == .success,
      let windows = windowsRef as? [AXUIElement]
    else { continue }
    for window in windows {
      guard let short = frame(of: window), isShort(short) else { continue }
      var full = CGSize(width: short.width, height: screen.maxY - short.minY)
      guard let value = AXValueCreate(.cgSize, &full) else { continue }
      let result = AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value)
      guard result == .success else {
        log("could not grow \(name)'s window, AX error \(result.rawValue)")
        continue
      }
      // An app whose screen size is stale reports success and keeps the short height.
      usleep(300_000)
      let height = frame(of: window)?.height ?? short.height
      log(height > full.height - 2
        ? "grew \(name)'s window from \(Int(short.height)) to \(Int(height)) points"
        : "could not grow \(name)'s window, it stayed at \(Int(height)) points")
    }
  }
}

var stuckReadings = 0
var restartsLeftStuck = 0
var lastRestartAfterReset = Date.distantPast
var heldReadings = 0
var heldHeight: CGFloat = 0
let first = readDockRect()
log("started, auto-hide \(autoHideEnabled() ? "on" : "off"), Dock rectangle "
  + "\(Int(first.rect.width))x\(Int(first.rect.height)), read error \(first.error)")
#if RESIZE_ONCE
growShortWindows(reservedHeight: 90)
exit(0)
#endif
let promptOption = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
let trusted = AXIsProcessTrustedWithOptions([promptOption: true] as CFDictionary)
log(trusted
  ? "has Accessibility permission"
  : "asked for Accessibility permission, needed to grow short windows back")
while true {
  sleep(interval)
  #if FORCE_STUCK
  let reserved: CGRect? = CGRect(x: 0, y: 0, width: 1, height: 1)
  #else
  let reserved = autoHideEnabled() ? reservedDockSpace() : nil
  #endif
  guard let reserved else {
    if restartsLeftStuck > 0 { log("Dock space cleared") }
    if heldReadings >= 2 { growShortWindows(reservedHeight: heldHeight) }
    stuckReadings = 0
    restartsLeftStuck = 0
    heldReadings = 0
    continue
  }
  heldReadings += 1
  heldHeight = reserved.height
  stuckReadings += 1
  guard stuckReadings >= readingsBeforeRestart else { continue }
  stuckReadings = 0
  let size = "\(Int(reserved.width))x\(Int(reserved.height))"
  if Date().timeIntervalSince(lastRestartAfterReset) > 60, resetDockRect() {
    // Until the Dock restarts, WindowManager and running apps keep the old height and clamp
    // windows to it.
    log("hidden Dock reserved \(size) points, a reset of its rectangle cleared it, restarting the Dock")
    restart("Dock")
    lastRestartAfterReset = Date()
    sleep(3)
    continue
  }
  if nudgeDockSize() {
    log("hidden Dock reserved \(size) points, a nudge of its size cleared it")
    continue
  }
  guard restartsLeftStuck < restartsBeforeGivingUp else { continue }
  restartsLeftStuck += 1
  log("hidden Dock still reserves \(size) points after a reset and a nudge, restarting the Dock")
  restart("Dock")
  sleep(dockSettleSeconds)
  if autoHideEnabled(), let still = reservedDockSpace() {
    log("still \(Int(still.width))x\(Int(still.height)) after the Dock restart, restarting WindowManager")
    restart("WindowManager")
  }
  if restartsLeftStuck == restartsBeforeGivingUp {
    log("\(restartsBeforeGivingUp) rounds of restarts in a row, only resetting and nudging until the space clears")
  }
}
