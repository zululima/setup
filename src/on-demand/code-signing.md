---
trigger: tool :: ^Bash$ :: codesign[^|;&]*[[:space:]](-[[:alpha:]]*s|--sign)[[:space:]=] :: block
trigger: tool :: ^Bash$ :: codesign|find-identity|xcodebuild|CODE_SIGN|DEVELOPMENT_TEAM|devicectl :: context
---

# Code signing

- Code a session signs on the user's Macs takes the certificate that
  `~/.claude/about-me/code-signing.md`, a private file, names for its kind: one for an app that is
  the user's own project, whose identifiers and devices are registered in that certificate's team,
  and one for a tool that needs a lasting signature, such as one macOS grants a permission to.
  Each is signed with the certificate of its kind and no other, the file is read before every
  signing and before a reply names a team for a registration, and no reply argues for another. An
  installer in the setup repository reads the tool's identity from the `signing-identity` file
  beside it.
