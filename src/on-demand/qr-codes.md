---
trigger: prompt :: (^|[^[:alnum:]])qr([^[:alnum:]]|$|-?koodi|-?code)
trigger: tool :: ^(Bash|Write|Edit)$ :: CIQRCodeGenerator|qrencode|segno|qrcode :: context
---

# QR codes

- A QR code, or an address printed on a thing, leads to the page that the person holding a phone
  over it wants: a page made for its readers, such as a book's page at its publisher, never the
  source the session worked from, such as a repository of the manuscript: "surely [a GitHub
  repository] is not a good place for the link qr" [2026-12-29], said after a paper model of a book
  for an office shelf got a code to the repository its eBook was built from. Claude's reading: the
  session asks itself who scans the code and what they want next, loads the page with a phone's
  user agent before it draws the code, and the reply names the page and why it was picked.
- The code is read back from the file the user gets, such as the PDF, before the reply. On macOS
  Core Image draws nothing inside the Bash sandbox and reports no error, so a code drawn there comes
  out as a solid black square: draw it, and read it with Vision, outside the sandbox.
