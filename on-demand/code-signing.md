---
trigger: tool :: ^Bash$ :: codesign[^|;&]*[[:space:]](-[[:alpha:]]*s|--sign)[[:space:]=] :: block
trigger: tool :: ^Bash$ :: codesign|find-identity|xcodebuild|CODE_SIGN|DEVELOPMENT_TEAM|devicectl :: context
---

# Code signing

- Code a session signs on the user's Macs takes the certificate that
  `~/.claude/about-me/code-signing.md` names, a private file: a tool that needs a lasting
  signature, such as one macOS grants a permission to, is signed with that certificate and no
  other, and no reply argues for another. An installer in the setup repository reads the same
  identity from the `signing-identity` file beside it.
