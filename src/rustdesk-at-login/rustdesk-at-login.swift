// Opens RustDesk at login with its window hidden. RustDesk 1.5.5 shows and focuses its main
// window at every start, so `open -j` alone does not hide it.
import AppKit

let bundleID = "com.carriez.rustdesk"

func say(_ text: String) {
  print("\(Date().formatted(.iso8601)) \(text)")
}

func wait(_ seconds: Double) {
  RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
}

// RustDesk's --server process shares the bundle but has no Dock icon.
func mainApp() -> NSRunningApplication? {
  NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
    .first { $0.activationPolicy == .regular }
}

func hasWindowOnScreen(_ pid: pid_t) -> Bool {
  let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
  return windows.contains {
    $0[kCGWindowOwnerPID as String] as? pid_t == pid && $0[kCGWindowLayer as String] as? Int == 0
  }
}

if mainApp() != nil {
  say("RustDesk already runs, left as it is")
  exit(0)
}

let previous = NSWorkspace.shared.frontmostApplication
let open = Process()
open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
open.arguments = ["-g", "-j", "-b", bundleID]
try open.run()
open.waitUntilExit()
guard open.terminationStatus == 0 else {
  say("open failed with exit code \(open.terminationStatus)")
  exit(1)
}

let deadline = Date(timeIntervalSinceNow: 60)
var hiddenAt: Date?
while Date() < (hiddenAt?.addingTimeInterval(3) ?? deadline) {
  if let app = mainApp(), hasWindowOnScreen(app.processIdentifier) {
    app.hide()
    if hiddenAt == nil { hiddenAt = Date() }
  }
  wait(0.02)
  // A hidden RustDesk otherwise keeps the keyboard focus for some seconds.
  if let app = mainApp(), app.isHidden,
    NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier
  {
    previous?.activate()
  }
}

guard hiddenAt != nil, let app = mainApp() else {
  say("no RustDesk window within 60 s")
  exit(1)
}
say(hasWindowOnScreen(app.processIdentifier) ? "RustDesk opened, window still showing" : "RustDesk opened, window hidden")
