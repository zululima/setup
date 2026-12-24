---
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: "file_path":"[^"]*(View|Screen|Sheet|Tab|Row|Button)[^"/]*\.(swift|kt|dart)"|@Composable|some View :: context
trigger: prompt :: (phone|mobile|ios|iphone|android) (app|ui|screen|view)|(app|sovelluk[a-z]*)[^.?!]{0,30}(screen|button|näkymä|nappi)|puhelinsovellu|mobiilisovellu|swiftui|jetpack compose
---

# Screens of a phone app

- Before a phone app's screen is designed or changed, the session looks at how well-regarded iOS and
  Android apps do the same thing. Main actions and text fields sit at the bottom within thumb reach,
  and a tap outside a field closes the keyboard.
