// Starts shot-relay.sh beside it as a child and waits for it. macOS silently
// denies iCloud Drive to a LaunchAgent that runs /bin/zsh itself, since zsh is
// a platform binary it never asks about, but asks once for a program of its
// own, whose children then read the folder under that program's permission.
import Foundation

let dir = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
    .deletingLastPathComponent()
let script = dir.appendingPathComponent("shot-relay.sh").path
var argv: [UnsafeMutablePointer<CChar>?] = [strdup("/bin/zsh"), strdup(script), nil]
var pid = pid_t()
let err = posix_spawn(&pid, "/bin/zsh", nil, nil, &argv, environ)
if err != 0 {
    FileHandle.standardError.write(Data("cannot start \(script): \(String(cString: strerror(err)))\n".utf8))
    exit(1)
}
var status: Int32 = 0
while waitpid(pid, &status, 0) == -1 && errno == EINTR {}
exit(status & 0x7f == 0 ? (status >> 8) & 0xff : 1)
