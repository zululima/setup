---
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: "file_path":"[^"]*(\.(swift|kt|dart|entitlements)|/AndroidManifest\.xml|/build\.gradle(\.kts)?|/Info\.plist|/project\.(yml|pbxproj)|/pubspec\.yaml|/tauri\.conf\.json)" :: context
trigger: tool :: ^Bash$ :: xcodebuild|xcodegen|gradlew|notarytool|altool|fastlane|flutter[[:space:]]+build :: context
trigger: prompt :: (phone|mobile|ios|iphone|android|mac|desktop|chat|our|my|the) app([^[:alpha:]]|$)|testflight|(play|app) store|min ?sdk|minimum (os|android|ios|macos)|(is.?n.?t|not|no longer) .?supported|shar(e|es|ing) [^.?!]{0,20}location|invite (link|code|screen|people|someone|a )|(^|[^[:alpha:]])npubs?([^[:alpha:]]|$)|(notification|location|camera|microphone|mic|accessibility|recording) permission|sovelluks|kutsulink|sijain[a-zäö]* jak
---

# Apps people use

- Before a build's minimum OS version and processor types are set, the session checks them against
  every device the user means to run it on. One that would be left out is named and asked about
  before the build ships.
- A feature of an app that depends on a permission of the operating system, such as notifications,
  checks whether it was granted and shows a visible fallback when it was not. The denied case is
  tested before the feature is called done.
- An app never starts to share a person's location or other personal data with someone until that
  person has confirmed it for that recipient. Adding a contact is no such confirmation.
- An app made for ordinary people shows no raw keys, internal ids or debug logs, and connects people
  through an invite link or a QR code. A debugging view exists only in test builds, which is checked
  before a store build goes out, and logs are collected only with the person's permission.
