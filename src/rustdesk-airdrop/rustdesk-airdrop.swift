// Keeps awdl0, the direct Wi-Fi link behind AirDrop, down while RustDesk has a session open, and
// brings it back up when the session ends. While that link is up, the radio leaves the Wi-Fi
// channel on a fixed beat, which a remote desktop shows as a stutter.
//
// RustDesk asks macOS to keep the display awake for as long as a session is open, and only then.
// macOS announces no change of such requests, so a write to RustDesk's log, which it makes as a
// session opens and closes, is what has this look at them.
//
// usage: rustdesk-airdrop <RustDesk's log folder>
// LINK_FILE and HELD_FILE are for a test run without root: a file then stands for the link.
import Foundation
import IOKit.pwr_mgt

let environment = ProcessInfo.processInfo.environment
let linkFile = environment["LINK_FILE"]
let heldFile = environment["HELD_FILE"] ?? "/var/run/local.claude.rustdesk-airdrop.held"
guard CommandLine.arguments.count == 2 else {
  print("usage: rustdesk-airdrop <RustDesk's log folder>")
  exit(2)
}
let logFolder = CommandLine.arguments[1]
let logFile = logFolder + "/RustDesk_rCURRENT.log"
setvbuf(stdout, nil, _IOLBF, 0)

let clock = DateFormatter()
clock.locale = Locale(identifier: "en_US_POSIX")
clock.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
func note(_ text: String) { print(clock.string(from: Date()), text) }

// The ioctl numbers are macros Swift does not import: _IOWR('i', 17) and _IOW('i', 16) of ifreq.
let getFlags: UInt = 0xc020_6911
let setFlags: UInt = 0x8020_6910

func withLinkFlags(_ change: ((Int16) -> Int16)?) -> Int16? {
  let fd = socket(AF_INET, SOCK_DGRAM, 0)
  guard fd >= 0 else { return nil }
  defer { close(fd) }
  var request = ifreq()
  withUnsafeMutableBytes(of: &request.ifr_name) { $0.copyBytes(from: Array("awdl0".utf8)) }
  guard ioctl(fd, getFlags, &request) == 0 else { return nil }
  if let change {
    request.ifr_ifru.ifru_flags = change(request.ifr_ifru.ifru_flags)
    guard ioctl(fd, setFlags, &request) == 0 else { return nil }
  }
  return request.ifr_ifru.ifru_flags
}

func linkIsUp() -> Bool {
  if let linkFile { return (try? String(contentsOfFile: linkFile, encoding: .utf8)) == "up" }
  return (withLinkFlags(nil) ?? 0) & Int16(IFF_UP) != 0
}

func setLink(up: Bool) -> Bool {
  if let linkFile {
    return (try? (up ? "up" : "down").write(toFile: linkFile, atomically: true, encoding: .utf8)) != nil
  }
  return withLinkFlags { up ? $0 | Int16(IFF_UP) : $0 & ~Int16(IFF_UP) } != nil
}

func sessionIsOpen() -> Bool {
  var list: Unmanaged<CFDictionary>?
  guard IOPMCopyAssertionsByProcess(&list) == kIOReturnSuccess,
    let requests = list?.takeRetainedValue() as? [NSNumber: [[String: Any]]]
  else { return false }
  return requests.values.joined().contains {
    $0["Process Name"] as? String == "RustDesk"
      && $0["AssertType"] as? String == "NoDisplaySleepAssertion"
  }
}

func isHeld() -> Bool { access(heldFile, F_OK) == 0 }

func release() {
  guard isHeld() else { return }
  guard setLink(up: true) else { return note("could not turn the link on: \(String(cString: strerror(errno)))") }
  unlink(heldFile)
  note("link on")
}

var linkEvents: DispatchSourceRead?

func watchLink(_ on: Bool) {
  guard on != (linkEvents != nil) else { return }
  if !on {
    linkEvents?.cancel()
    linkEvents = nil
    return
  }
  let fd = socket(PF_ROUTE, SOCK_RAW, 0)
  guard fd >= 0 else { return }
  _ = fcntl(fd, F_SETFL, O_NONBLOCK)
  let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
  source.setEventHandler {
    var buffer = [UInt8](repeating: 0, count: 4096)
    while read(fd, &buffer, buffer.count) > 0 {}
    check()
  }
  source.setCancelHandler { close(fd) }
  source.resume()
  linkEvents = source
}

func check() {
  guard sessionIsOpen() else {
    release()
    watchLink(false)
    return
  }
  if linkIsUp() {
    let again = isHeld()
    // The file comes first, so that a start after a crash knows to turn the link back on.
    FileManager.default.createFile(atPath: heldFile, contents: nil)
    if setLink(up: false) {
      note(again ? "macOS turned the link on, off again" : "RustDesk session open, link off")
    } else {
      note("could not turn the link off: \(String(cString: strerror(errno)))")
      unlink(heldFile)
    }
  }
  watchLink(isHeld())
}

var pending: DispatchWorkItem?

func checkNowAndAfterTheLastWrite() {
  check()
  pending?.cancel()
  let item = DispatchWorkItem { check() }
  pending = item
  DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: item)
}

func watch(_ path: String, _ events: DispatchSource.FileSystemEvent, _ handler: @escaping (DispatchSource.FileSystemEvent) -> Void)
  -> DispatchSourceFileSystemObject?
{
  let fd = open(path, O_EVTONLY)
  guard fd >= 0 else { return nil }
  let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: events, queue: .main)
  source.setEventHandler { [unowned source] in handler(source.data) }
  source.setCancelHandler { close(fd) }
  source.resume()
  return source
}

var folderEvents: DispatchSourceFileSystemObject?
var fileEvents: DispatchSourceFileSystemObject?

// RustDesk renames its log and starts a new one each time it starts.
func watchLogs() {
  if folderEvents == nil {
    folderEvents = watch(logFolder, [.write, .delete, .rename]) { event in
      if !event.isDisjoint(with: [.delete, .rename]) {
        folderEvents?.cancel()
        folderEvents = nil
      }
      fileEvents?.cancel()
      fileEvents = nil
      watchLogs()
      checkNowAndAfterTheLastWrite()
    }
  }
  if fileEvents == nil {
    fileEvents = watch(logFile, [.write, .extend, .delete, .rename]) { event in
      if !event.isDisjoint(with: [.delete, .rename]) {
        fileEvents?.cancel()
        fileEvents = nil
      }
      checkNowAndAfterTheLastWrite()
    }
  }
}

let stops = [SIGTERM, SIGINT, SIGHUP].map { number in
  signal(number, SIG_IGN)
  let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
  source.setEventHandler {
    release()
    exit(0)
  }
  source.resume()
  return source
}

// RustDesk writes nothing when it crashes, so this ends the hold then.
let fallback = DispatchSource.makeTimerSource(queue: .main)
fallback.schedule(deadline: .now(), repeating: 10, leeway: .seconds(3))
fallback.setEventHandler {
  watchLogs()
  check()
}
fallback.resume()

note("started")
dispatchMain()
