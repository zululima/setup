---
trigger: prompt :: (^|[^[:alnum:]])qr([^[:alnum:]]|$|-?koodi|-?code)
trigger: tool :: ^(Bash|Write|Edit)$ :: CIQRCodeGenerator|qrencode|segno|qrcode :: context
---

# QR codes

- A QR code, or an address printed on a thing, gives the person holding a phone over it the thing
  itself, such as the text of the book it stands for, free to read on that phone. It leads neither to
  the source the session worked from nor to a shop: "surely [a GitHub repository] is not a good place
  for the link qr", then "qr now links to to buy the pdf but we just built the pdf", "i mean the
  epub" [2026-12-29], said about a paper model of a book for an office shelf, whose code first led to
  the manuscript's repository and then to the publisher's page that sells the eBook.
- When the prompt names no page, the session asks before it draws the code: it letters the pages that
  give the thing, each with what a stranger who scans it sees, whether it is the whole of it and what
  it costs them. A file the session made that the user may not pass on, such as a copy of a book for
  their own use, is named there with the reason and with who could open it. Each page is loaded with a
  phone's user agent first.
- The code is read back from the file the user gets, such as the PDF, before the reply. On macOS
  Core Image draws nothing inside the Bash sandbox and reports no error, so a code drawn there comes
  out as a solid black square: draw it, and read it with Vision, outside the sandbox.
