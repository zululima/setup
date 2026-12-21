---
trigger: tool :: ^Bash$ :: (^|[^[:alnum:]_.-])yt-dlp[[:space:]][^|;&]*https?://|(^|[^[:alnum:]_.-])ffmpeg([[:space:]][^|;&]*)?[[:space:]]-i[[:space:]] :: block
trigger: tool :: ^Bash$ :: yt-dlp|ffmpeg|ffprobe :: context
trigger: prompt :: yt-?dlp|youtube|video
---

# Videos

- A video a session downloads for the user is the best quality H.264 video with AAC audio in an
  mp4, which messengers such as Signal play. A higher resolution that only VP9 or AV1 offers is
  passed over. With yt-dlp that is `-S vcodec:h264,res,acodec:aac --merge-output-format mp4`.
- The reply gives the file's resolution and bitrates from ffprobe and the highest resolution
  `yt-dlp -F` lists in any codec.
- The same holds for a video a session converts or makes for the user, and a source with no H.264
  stream is re-encoded with ffmpeg's libx264 and aac.
