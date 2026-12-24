---
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: "file_path":"[^"]*\.github/(workflows|actions)/ :: block
trigger: tool :: ^Bash$ :: (>|tee |cp |mv |sed -i|perl -i|git add )[^|;&]*\.github/(workflows|actions)/ :: block
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: ignoreBuildErrors|ignoreDuringBuilds|noEmitOnError|continue-on-error|\\"strict\\": ?(true|false) :: context
trigger: prompt :: github actions?|(^|[^[:alpha:]])ci([^[:alpha:]]|$)|strict build
---

# CI workflows

- Add no CI workflow or GitHub Action to a repository unless the user asks. It runs
  third-party code that can read every file, often by a tag its publisher can move, and an ask
  rule prompts for edits under `.github/workflows/`. When a change removes a check, such as a
  strict build, say so in the reply and offer a replacement as a choice instead of adding one.
