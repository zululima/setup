// Puts the Terminal pane of the Claude app under the other side panes, by dragging its tab, since
// neither a tool nor a menu of the app gives that place.
// Usage: split-terminal <session title>
// It waits up to 40 seconds for a moment with the app in front with that session and the mouse and
// keyboard left alone for 2 seconds, takes the pointer for about a second and puts it and the typing
// cursor back.
// Exit: 0 under the other panes, 1 bad call or no access, 4 not now, 6 not moved, 8 landed elsewhere,
// 9 someone used the mouse meanwhile.

import ApplicationServices
import Cocoa

let terminalLabel = "Terminal"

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
  let path = NSHomeDirectory() + "/Library/Logs/split-terminal.log"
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

// A group is a row of tabs with the pane under it, where the front tab shows. Tabs the row has no
// room for stand in the menu of its More tabs button.
struct Group {
  var tabs: [AXUIElement] = []
  var more: AXUIElement?
  var strip = CGRect.null
  var pane = CGRect.null
  var terminal: AXUIElement? { tabs.first { label($0) == terminalLabel } }
}
func read() -> [Group] {
  var groups: [Group] = []
  var panes: [CGRect] = []
  var buttons: [AXUIElement] = []
  guard let window = window() else { return [] }
  visit(window) { element in
    if text(element, "AXRole") == "AXTabGroup", label(element) == "Side panel tabs" {
      var group = Group(strip: frame(element))
      visit(element) { if text($0, "AXSubrole") == "AXTabButton" { group.tabs.append($0) } }
      groups.append(group)
    }
    if text(element, "AXSubrole") == "AXLandmarkRegion" { panes.append(frame(element)) }
    if text(element, "AXRole") == "AXPopUpButton", label(element) == "More tabs" { buttons.append(element) }
  }
  for index in groups.indices {
    let strip = groups[index].strip
    let middle = CGPoint(x: strip.midX, y: strip.midY)
    let around = panes.filter { $0.contains(middle) }
    let pane = around.min { $0.width * $0.height < $1.width * $1.height } ?? .null
    groups[index].pane = pane
    groups[index].more = buttons.first { pane.contains(frame($0)) }
  }
  return groups
}

// Where the Terminal stands: with no pane beside it, under the others, behind them in a menu, or with
// a tab to drag under the pane that shows.
enum Place { case alone, under, behind(Group), movable(tab: AXUIElement, over: CGRect) }
func place(_ groups: [Group]) -> Place {
  guard let own = groups.first(where: { $0.terminal != nil }), let tab = own.terminal else {
    return groups.first { $0.more != nil }.map { .behind($0) } ?? .alone
  }
  if own.tabs.count > 1 || own.more != nil { return .movable(tab: tab, over: own.pane) }
  let others = groups.filter { $0.terminal == nil && !$0.tabs.isEmpty && !$0.pane.isNull }
  if others.isEmpty { return .alone }
  let isUnder = others.contains { $0.pane.maxY <= own.pane.minY + 12 && $0.pane.minX < own.pane.maxX && $0.pane.maxX > own.pane.minX }
  let tallest = others.max { $0.pane.height < $1.pane.height }!
  return isUnder ? .under : .movable(tab: tab, over: tallest.pane)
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
  guard let tab = read().compactMap(\.terminal).first else { return }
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

// Brings a tab to the front from the More tabs menu, and closes the menu when the tab is not in it.
func bringForward(_ name: String, in group: Group) -> Bool {
  func item() -> AXUIElement? {
    var found: AXUIElement?
    if let window = window() { visit(window) { if found == nil, text($0, "AXRole") == "AXMenuItem", label($0) == name { found = $0 } } }
    return found
  }
  guard let more = group.more else { return false }
  AXUIElementPerformAction(more, "AXPress" as CFString)
  for _ in 0..<15 where item() == nil { pause(0.1) }
  guard let item = item() else {
    AXUIElementPerformAction(more, "AXPress" as CFString)
    return false
  }
  AXUIElementPerformAction(item, "AXPress" as CFString)
  for _ in 0..<15 {
    pause(0.1)
    if read().contains(where: { $0.tabs.contains { label($0) == name } }) { return true }
  }
  return false
}

listen(true)
var before = read()
for _ in 0..<8 where before.isEmpty {
  pause(0.5)
  before = read()
}
guard window() != nil else { leave(4) }
if before.isEmpty { leave(6, "no side pane in view") }
if case .under = place(before) { leave(0) }

// The first read takes seconds, since the app builds that tree then, so it comes before the pause in
// use and only a quick one follows, as the panes may have moved meanwhile.
let deadline = Date(timeIntervalSinceNow: 40)
while !isIdle() {
  guard Date() < deadline, window() != nil else { leave(4) }
  pause(0.1)
}
before = read()
if case .under = place(before) { leave(0) }

let cursor = attribute(root, "AXFocusedUIElement") as! AXUIElement?
func putCursorBack() { if let cursor { AXUIElementSetAttributeValue(cursor, "AXFocused" as CFString, kCFBooleanTrue) } }
var hidden: String?
func leaveAsItWas(_ code: Int32, _ line: String? = nil) -> Never {
  if let hidden, let group = read().first(where: { $0.terminal != nil }) { _ = bringForward(hidden, in: group) }
  putCursorBack()
  leave(code, line)
}
if case .behind(let group) = place(before) {
  guard isIdle() else { leave(4) }
  hidden = group.tabs.first.map(label)
  guard bringForward(terminalLabel, in: group) else { leaveAsItWas(6, "the Terminal tab did not come forward") }
  before = read()
}
guard case .movable(let tab, let over) = place(before) else { leave(4) }
guard over.height >= 240 else { leaveAsItWas(6, "the pane is too low, \(over)") }

let grip = CGPoint(x: frame(tab).minX + 18, y: frame(tab).midY)
// The app reads the lowest tenth of a pane as the place under it, and the window's last points as the
// place under everything, the chat included.
let drop = CGPoint(x: over.midX, y: over.maxY - over.height * 0.1)
guard let number = appWindow(at: grip), appWindow(at: drop) == number, isIdle(), window() != nil else { leaveAsItWas(4) }

let isLeftAlone = drag(from: grip, to: drop)
pause(0.8)
let after = read()
putCursorBack()

let frames = after.map { "\($0.tabs.map(label)) \($0.pane)" }.joined(separator: ", ")
// Under the chat too is under the side panes as well, so the width says which of the two it is.
let own = after.first { $0.terminal != nil }
if case .under = place(after), let own, own.pane.width <= (after.filter { $0.terminal == nil }.map(\.pane.width).max() ?? 0) + 2 {
  leave(0, "under the other panes, \(frames), cursor in \(cursor.map { text($0, "AXRole") } ?? "nothing")")
}
if after.count != before.count {
  putBack()
  leave(8, "landed elsewhere, \(frames)")
}
leaveAsItWas(isLeftAlone ? 6 : 9, isLeftAlone ? "not moved, \(frames)" : "someone used the mouse")
