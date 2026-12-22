---
trigger: tool :: ^Bash$ :: (soffice|libreoffice)[^|;&]*--convert-to :: context
---

# LibreOffice conversions

- `soffice --convert-to` does not work inside the Bash sandbox, on macOS or on Linux: it leaves no
  file, and exits 1 with no message or says `ERROR: no valid pipe path found`. Run it again at once
  with `dangerouslyDisableSandbox`, before any change to its arguments or profile, and write its
  paths out, since `$TMPDIR` is another folder outside the sandbox.
- On a Mac, LibreOffice does not find the system's own fonts: Arial comes out as Liberation Sans,
  and Japanese goes missing. When the source uses such a font, set `FONTCONFIG_FILE` in the same
  call to a `fonts.conf` with a `<dir>` each for `/System/Library/Fonts` and `/Library/Fonts`, and
  check with `pdffonts` that the PDF has the source's fonts.
