// display-black keeps chosen displays black while the lid is shut: it sets their gamma to zero
// and keeps them awake, so they show nothing and the Mac does not lock. The LaunchAgent
// local.claude.display-black runs it with the black-screens file beside this source.
// Build: swiftc -O -o ~/bin/display-black ~/.claude/lid-sleep/display-black.swift
//   display-black               lists the online displays as vendor:model and name
//   display-black watch <file>  keeps the displays <file> lists black while the lid is shut
// macOS puts a display's colours back when the process that set them exits.
import CoreGraphics
import Foundation
import IOKit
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

func listed(_ path: String) -> Set<String> {
  guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
  return Set(text.split(separator: "\n").compactMap { line in
    let first = String(line.split(separator: " ").first ?? "")
    return first.range(of: "^[0-9a-f]+:[0-9a-f]+$", options: .regularExpression) == nil ? nil : first
  })
}

let args = Array(CommandLine.arguments.dropFirst())
let presence = "/tmp/claude-client-present"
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

func pace(_ seconds: Double) {
  guard seconds != interval else { return }
  interval = seconds
  timer.schedule(deadline: .now() + seconds, repeating: seconds)
}

func log(_ text: String) {
  print(stamp.string(from: Date()), text)
  fflush(stdout)
}

func restore(_ why: String) {
  if !blacked.isEmpty {
    CGDisplayRestoreColorSyncSettings()
    log("\(why), colours back on " + blacked.values.sorted().joined(separator: ", "))
    blacked = [:]
  }
  if awake != 0 { IOPMAssertionRelease(awake); awake = 0 }
  if tookPresence {
    if !screenLocked() { FileManager.default.createFile(atPath: presence, contents: nil) }
    tookPresence = false
  }
}

// Removing the presence file tells Claude Code that nobody watches the screen, so pushes reach the
// phone while it is black; the lock listener only rewrites the file as the screen locks or unlocks.
func update() {
  let shut = lidShut()
  let wanted = listed(listFile)
  let targets = shut ? online().filter { wanted.contains(key($0)) } : []
  pace(targets.isEmpty ? 2 : 0.5)
  if targets.isEmpty { return restore(shut ? "screen gone" : "lid open") }
  if awake == 0 {
    IOPMAssertionCreateWithName(
      kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
      "display-black keeps a black screen awake so the Mac does not lock" as CFString, &awake)
  }
  if !tookPresence {
    try? FileManager.default.removeItem(atPath: presence)
    tookPresence = true
  }
  // macOS can put a display's colour profile back when the displays change, as when the lid shuts,
  // so every tick sets the table again.
  for display in targets {
    let undone = blacked[key(display)] != nil && !isBlack(display)
    guard CGSetDisplayTransferByTable(display, 2, zero, zero, zero) == .success else { continue }
    if undone { log("colours came back on \(name(display)), blacked again") }
    if blacked[key(display)] == nil {
      blacked[key(display)] = name(display)
      log("lid shut, \(name(display)) blacked out")
    }
  }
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
    source.setEventHandler { restore("stopped"); exit(0) }
    source.resume()
    sources.append(source)
  }
  let port = IONotificationPortCreate(kIOMainPortDefault)
  IONotificationPortSetDispatchQueue(port, .main)
  var notifier: io_object_t = 0
  IOServiceAddInterestNotification(port, rootDomain, "IOGeneralInterest", { _, _, _, _ in
    update()
  }, nil, &notifier)
  CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
    if !flags.contains(.beginConfigurationFlag) { DispatchQueue.main.async { update() } }
  }, nil)
  timer.schedule(deadline: .now(), repeating: interval)
  timer.setEventHandler { update() }
  timer.resume()
  CFRunLoopRun()
default:
  FileHandle.standardError.write("usage: display-black [watch <file>]\n".data(using: .utf8)!)
  exit(2)
}
