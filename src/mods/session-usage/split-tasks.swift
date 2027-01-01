// Puts the Background tasks pane of the Claude app under the pane it shares with the Terminal, by
// dragging its tab, since neither a tool nor a menu of the app gives that place.
// Usage: split-tasks <session title>
// It drags only while the app is in front with that session and nobody has used the mouse or keyboard
// for 2 seconds, takes the pointer for about a second and puts it and the typing cursor back.
// Exit: 0 under the other pane, 1 bad call or no access, 4 not now, 6 not moved, 8 landed elsewhere,
// 9 someone used the mouse meanwhile.

import ApplicationServices
import Cocoa

let tasks = "Background tasks"

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
  var value: CFTypeRef?
  return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}
func text(_ element: AXUIElement, _ name: String) -> String { attribute(element, name) as? String ?? "" }
func children(_ element: AXUIElement) -> [AXUIElement] { attribute(element, "AXChildren") as? [AXUIElement] ?? [] }
func label(_ element: AXUIElement) -> String {
  let title = text(element, "AXTitle")
  return title.isEmpty ? text(element, "AXDescription") : title
}
func frame(_ element: AXUIElement) -> CGRect {
  var rect = CGRect.zero
  if let value = attribute(element, "AXFrame") { AXValueGetValue(value as! AXValue, .cgRect, &rect) }
  return rect
}
func visit(_ element: AXUIElement, _ depth: Int = 0, _ body: (AXUIElement) -> Void) {
  if depth > 60 { return }
  body(element)
  for child in children(element) { visit(child, depth + 1, body) }
}
func pause(_ seconds: Double) { RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds)) }

let log = FileHandle(forWritingAtPath: {
  let path = NSHomeDirectory() + "/Library/Logs/split-tasks.log"
  if !FileManager.default.fileExists(atPath: path) { FileManager.default.createFile(atPath: path, contents: nil) }
  return path
}())
func say(_ line: String) {
  log?.seekToEndOfFile()
  log?.write(Data("\(ISO8601DateFormatter().string(from: Date())) \(line)\n".utf8))
}

guard CommandLine.arguments.count == 2, !CommandLine.arguments[1].isEmpty else { exit(1) }
let title = CommandLine.arguments[1]
guard let app = NSWorkspace.shared.frontmostApplication, app.bundleIdentifier == "com.anthropic.claudefordesktop" else { exit(4) }

func isIdle() -> Bool {
  CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!) >= 2
    && !CGEventSource.buttonState(.combinedSessionState, button: .left)
}
guard isIdle() else { exit(4) }
guard AXIsProcessTrusted() else {
  say("no accessibility access")
  exit(1)
}

let pid = app.processIdentifier
let root = AXUIElementCreateApplication(pid)
AXUIElementSetMessagingTimeout(root, 2)

func window() -> AXUIElement? {
  guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid, let value = attribute(root, "AXFocusedWindow") else { return nil }
  let window = value as! AXUIElement
  return text(window, "AXTitle").contains(title) ? window : nil
}
guard window() != nil else { exit(4) }

struct Panel {
  var groups = 0
  var tab: AXUIElement?
  var pane = CGRect.null
}
func read() -> Panel {
  var panel = Panel()
  guard let window = window() else { return panel }
  visit(window) { element in
    let subrole = text(element, "AXSubrole")
    if text(element, "AXRole") == "AXTabGroup", label(element) == "Side panel tabs" { panel.groups += 1 }
    if subrole == "AXTabButton", label(element) == tasks { panel.tab = element }
    if subrole == "AXLandmarkRegion", label(element) == tasks { panel.pane = frame(element) }
  }
  return panel
}

// The app builds the tree its panes are read from only while something asks for it.
let wasListening = attribute(root, "AXManualAccessibility") as? Bool == true
func listen(_ on: Bool) {
  if !wasListening { AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, on ? kCFBooleanTrue : kCFBooleanFalse) }
}
func leave(_ code: Int32, _ line: String? = nil) -> Never {
  if let line { say("\(line), exit \(code), \"\(title)\"") }
  listen(false)
  exit(code)
}

// The app's window at a point, and nil where another window or an open menu lies over it.
func appWindow(at point: CGPoint) -> Int? {
  let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
  let menu = Int(CGWindowLevelForKey(.popUpMenuWindow))
  for window in windows {
    let layer = window[kCGWindowLayer as String] as? Int
    guard layer == 0 || layer == menu, let bounds = window[kCGWindowBounds as String] as! CFDictionary?,
      let rect = CGRect(dictionaryRepresentation: bounds), rect.contains(point)
    else { continue }
    return layer == 0 && window[kCGWindowOwnerPID as String] as? pid_t == pid ? window[kCGWindowNumber as String] as? Int : nil
  }
  return nil
}

func pointer() -> CGPoint { CGEvent(source: nil)?.location ?? .zero }

// False when someone moved the mouse or the session went away: the tab is then let go where it was.
func drag(from start: CGPoint, to end: CGPoint) -> Bool {
  let source = CGEventSource(stateID: .hidSystemState)
  func send(_ type: CGEventType, _ point: CGPoint) {
    let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
    event?.setIntegerValueField(.mouseEventClickState, value: 1)
    event?.post(tap: .cghidEventTap)
  }
  let home = pointer()
  var at = start
  var isTaken = false
  func move(_ point: CGPoint) {
    if isTaken { return }
    let real = pointer()
    if hypot(real.x - at.x, real.y - at.y) > 6 || NSWorkspace.shared.frontmostApplication?.processIdentifier != pid {
      isTaken = true
      return
    }
    at = point
    send(.leftMouseDragged, point)
    usleep(12_000)
  }

  send(.mouseMoved, start)
  usleep(60_000)
  send(.leftMouseDown, start)
  usleep(90_000)
  for step in 1...6 { move(CGPoint(x: start.x, y: start.y + CGFloat(step) * 3)) }
  let lifted = at
  for step in 1...30 {
    let part = CGFloat(step) / 30
    move(CGPoint(x: lifted.x + (end.x - lifted.x) * part, y: lifted.y + (end.y - lifted.y) * part))
  }
  for step in 0..<12 {
    move(CGPoint(x: end.x + CGFloat(step % 2), y: end.y))
    usleep(18_000)
  }
  if isTaken {
    send(.leftMouseDragged, start)
    usleep(20_000)
    send(.leftMouseUp, start)
    return false
  }
  send(.leftMouseUp, at)
  usleep(40_000)
  CGWarpMouseCursorPosition(home)
  CGAssociateMouseAndMouseCursorPosition(1)
  return true
}

// Move to, then Side panel, in the tab's own menu puts the pane back among the tabs.
func putBack() {
  guard let tab = read().tab else { return }
  AXUIElementPerformAction(tab, "AXShowMenu" as CFString)
  for step in ["Move to", "Side panel"] {
    var item: AXUIElement?
    for _ in 0..<12 where item == nil {
      pause(0.15)
      for child in children(root) where text(child, "AXRole") != "AXMenuBar" {
        visit(child) { if item == nil, text($0, "AXRole") == "AXMenuItem", label($0) == step { item = $0 } }
      }
    }
    guard let item else { break }
    AXUIElementPerformAction(item, "AXPress" as CFString)
  }
  pause(0.5)
  for menu in children(root) where text(menu, "AXRole") == "AXMenu" { AXUIElementPerformAction(menu, "AXCancel" as CFString) }
}

listen(true)
var before = read()
for _ in 0..<8 where before.tab == nil || before.pane.isNull {
  pause(0.5)
  before = read()
}
guard window() != nil else { leave(4) }
guard let tab = before.tab, before.pane.height >= 240 else { leave(6, "no tab in view, or the pane is too low") }

let grip = CGPoint(x: frame(tab).minX + 18, y: frame(tab).midY)
// The app reads the lowest tenth of a pane as the place under it, and the window's last points as the
// place under everything, the chat included.
let drop = CGPoint(x: before.pane.midX, y: before.pane.maxY - before.pane.height * 0.1)
let cursor = attribute(root, "AXFocusedUIElement") as! AXUIElement?
guard let number = appWindow(at: grip), appWindow(at: drop) == number, isIdle(), window() != nil else { leave(4) }

let isLeftAlone = drag(from: grip, to: drop)
pause(0.8)
let after = read()
if let cursor { AXUIElementSetAttributeValue(cursor, "AXFocused" as CFString, kCFBooleanTrue) }

let isUnder = after.groups == before.groups + 1 && abs(after.pane.minX - before.pane.minX) <= 2
  && abs(after.pane.width - before.pane.width) <= 2 && abs(after.pane.maxY - before.pane.maxY) <= 2
  && after.pane.minY > before.pane.minY + 60
if isUnder { leave(0, "under the other pane, \(before.pane) to \(after.pane), cursor in \(cursor.map { text($0, "AXRole") } ?? "nothing")") }
if after.groups != before.groups {
  putBack()
  leave(8, "landed elsewhere, \(after.pane)")
}
leave(isLeftAlone ? 6 : 9, isLeftAlone ? "not moved" : "someone used the mouse")
