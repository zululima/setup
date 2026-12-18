// display-black blacks out chosen displays by setting their gamma to zero: they stay on, so the
// Mac does not lock, but show nothing. lid-sleep.sh runs it for the displays in black-screens.
// Build: swiftc -O -o ~/bin/display-black ~/.claude/lid-sleep/display-black.swift
//   display-black                             lists the online displays as vendor:model and name
//   display-black present <vendor:model>...   prints the name of the first one online, or fails
//   display-black hold <vendor:model>...      keeps them black while the lid stays shut
// macOS puts a display's colours back when the process that set them exits, so a hold ends on
// TERM, as the lid opens and when the script that started it is gone.
import CoreGraphics
import Foundation
import IOKit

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

func lidShut() -> Bool {
  let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
  defer { IOObjectRelease(root) }
  let state = IORegistryEntryCreateCFProperty(root, "AppleClamshellState" as CFString, nil, 0)
  return (state?.takeRetainedValue() as? Bool) ?? false
}

let args = Array(CommandLine.arguments.dropFirst())
let wanted = Set(args.dropFirst())
var sources: [DispatchSourceProtocol] = []
switch args.first {
case nil:
  for display in online() {
    print(key(display), name(display) + (isBlack(display) ? " (black)" : ""))
  }
case "present":
  guard let display = online().first(where: { wanted.contains(key($0)) }) else { exit(1) }
  print(name(display))
case "hold":
  let parent = getppid()
  let stamp = DateFormatter()
  stamp.dateFormat = "yyyy-MM-dd HH:mm:ss"
  let zero: [CGGammaValue] = [0, 0]
  var logged = Set<String>()
  func stop() -> Never {
    CGDisplayRestoreColorSyncSettings()
    exit(0)
  }
  for number in [SIGTERM, SIGINT] {
    signal(number, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
    source.setEventHandler { stop() }
    source.resume()
    sources.append(source)
  }
  let timer = DispatchSource.makeTimerSource(queue: .main)
  sources.append(timer)
  timer.schedule(deadline: .now(), repeating: 2)
  timer.setEventHandler {
    if !lidShut() || getppid() != parent { stop() }
    for display in online() where wanted.contains(key(display)) && !isBlack(display) {
      guard CGSetDisplayTransferByTable(display, 2, zero, zero, zero) == .success,
            logged.insert(key(display)).inserted else { continue }
      print(stamp.string(from: Date()), "lid shut,", name(display), "blacked out")
      fflush(stdout)
    }
  }
  timer.resume()
  dispatchMain()
default:
  FileHandle.standardError.write("usage: display-black [present | hold] vendor:model...\n".data(using: .utf8)!)
  exit(2)
}
