---
trigger: tool :: ^Bash$ :: -f[[:space:]]+avfoundation|AVCaptureDevice|AVAudioRecorder|inputNode|arecord|parec|pw-record|pw-cat[^|;&]*--record|(^|[^[:alnum:]_.-])rec[[:space:]]|ffmpeg[^|;&]*-f[[:space:]]+(pulse|alsa|pipewire)|(press|presslike|pressin)[[:space:]][^|;&]*(join|unmute|record|microphone) :: block
trigger: tool :: ^mcp__.*__(find|computer|type|click|left_click|form_input)$ :: "(query|text)":"[^"]*(join|unmute|microphone|mikrofoni|liity) :: block
trigger: prompt :: (^|[^[:alpha:]])(mic|mics|[[:alpha:]]*mikki|[[:alpha:]]*mikrofoni|microphone|voice|huddle|puhelu|puhelun|puheluun|recording|nauhoita|nauhoitus|speech|whisper)([^[:alpha:]]|$)|(voice|video|audio|group|zoom|teams|discord|slack) ?calls?|google meet|meet\.google
trigger: tool :: ^Bash$ :: set-default-source|easyeffects|wireplumber|pipewire\.conf\.d :: context
---

# Microphones

- A microphone of the user's comes on only after the user says yes to it: "Yes, add the rule"
  [2026-12-07], the answer to "Should sessions ask you before they turn on the Mac's microphone?",
  asked after a session testing a voice call joined a room from an app on the Mac in the middle of a
  turn and the menu bar's orange microphone lit up while the user was chatting elsewhere. Claude's
  reading: a step that turns on a microphone on any of the user's devices, such as joining a call or
  voice room, starting a recording or running a speech test, is asked about first in the next-step
  box, also inside a task the user already said go to and in a test whose result a log shows. The
  question names the app, what the microphone is for and how long it stays on or how many joins it
  covers, the yes covers only that, and the reply after it says whether the microphone is off again.
  Claude's own correction, 2026-12-08: a session named about 5 minutes for a voice room test on
  the Mac and left the room after 11, because it ended its turn with steps for the user and the
  microphone stayed on until the user answered. A microphone that is on when a turn ends is off
  again by the time the question named: the turn that ends starts a background wait of that
  length, which wakes the session to leave the room or stop the recording, whatever the user has
  done by then, and a test that needs longer asks again.
- A change to how a microphone reaches the apps, such as a new default microphone or a restart of
  the program that filters it, is called working only once the microphone still runs a minute later
  with an app recording from it, and once more after the filter program restarts by itself. The
  session first reads that program's idle timers and waits past the longest one. Claude's own
  correction, 2026-12-29: a session made a virtual microphone the default on the CachyOS desktop and
  checked it right after the switch. Easy Effects no longer saw an app behind it, so its idle timer
  let go of the voice microphone about ten seconds later, and the user sat in a call the next
  morning with no voice for about two minutes.
- A reply says that people in a call heard, missed or may have heard something only once the app's
  own log shows that someone else was in the call at that time. Signal on the CachyOS desktop writes
  it to `~/.config/Signal/logs/app.log`: the `device count` of a group call's peek results counts the
  user's own device too, so 1 is the user alone, and `Disable audio and outgoing media because there
  are no other devices` means that nothing is sent. Claude's own correction, 2026-12-29: two replies
  told the user that friends could not hear them at the start of a call and may have heard a click
  later, while that log showed the user alone in the call the whole time.
