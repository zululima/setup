---
trigger: tool :: ^Bash$ :: (^|[^[:alnum:]_.-])yt-dlp[[:space:]][^|;&]*https?://|(^|[^[:alnum:]_.-])ffmpeg([[:space:]][^|;&]*)?[[:space:]]-i[[:space:]] :: block
trigger: tool :: ^Bash$ :: yt-dlp|ffmpeg|ffprobe|(^|[^[:alnum:]_.-])(sox|afconvert|lame|opusenc|flac)[[:space:]] :: context
trigger: tool :: ^(Write|Edit|MultiEdit)$ :: <(audio|video)[[:space:]>]|new Audio\(|AudioContext :: context
trigger: prompt :: yt-?dlp|youtube|video|audio|soundtrack|voice ?over|podcast|(the|no|any|these|two) sounds|(^|[^[:alpha:]])(sound|recordings?|mp3|wav|m4a|ääni|äänen|äänet|ääntä|nauhoit[a-zäö]*|äänit[a-zäö]*)([^[:alpha:]]|$)
---

# Videos and sound

- A video a session downloads for the user is the best quality H.264 video with AAC audio in an
  mp4, which messengers such as Signal play. A higher resolution that only VP9 or AV1 offers is
  passed over. With yt-dlp that is `-S vcodec:h264,res,acodec:aac --merge-output-format mp4`.
- The reply gives the file's resolution and bitrates from ffprobe and the highest resolution
  `yt-dlp -F` lists in any codec.
- The same holds for a video a session converts or makes for the user, and a source with no H.264
  stream is re-encoded with ffmpeg's libx264 and aac.
- Before a session hands over audio, video or a page with sound, it measures the level of each
  source track and channel. What is too faint to hear is raised, and a microphone recorded on one
  channel goes into both ears.
