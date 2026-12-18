---
trigger: tool :: ^mcp__.*__(slack_read_file|read_file_content|download_file_content|download_gmail_attachment)$ :: . :: context
---

# Files a connector cannot open

- A file a connector cannot open gets one retry of the same call, then is opened in Chrome as the
  `chrome` skill says. When the file will be read again, ask the user for a copy in the project
  instead.
