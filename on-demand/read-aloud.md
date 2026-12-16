---
trigger: prompt :: text.to.speech|audiobook|äänikirj|(^|[^[:alpha:]-])aloud|ääneen|(audio|sound|speech|mp3|m4a|kuunnel).*(pdf|epub|chapter|(^|[^[:alpha:]])books?([^[:alpha:]]|$))|(pdf|epub|chapter|(^|[^[:alpha:]])books?([^[:alpha:]]|$)).*(audio|sound|speech|mp3|m4a|kuunnel)
trigger: tool :: ^(Bash|Write|Edit)$ :: kokoro|piper|espeak|edge-tts|mlx.audio|text.to.speech|(^|[^[:alnum:]_-])say -[vo] :: context
---

# Documents read aloud

- Text pulled from a PDF or another document for text-to-speech keeps every heading marked as
  a heading through the cleanup, section and subsection headings included, never as a plain
  paragraph. The speech step reads each heading on its own, with about two seconds of silence
  before it where a paragraph break gets under one, and about one second after it; a chapter
  title gets a longer pause still. Before generating audio, list the headings the cleanup found
  beside the table of contents and the heading-styled lines of the source, such as all-caps or
  bold lines, and account for each one.
