---
trigger: tool :: ^Bash$ :: -f[[:space:]]+avfoundation|AVCaptureDevice|AVAudioRecorder|inputNode|arecord|parec|pw-record|pw-cat[^|;&]*--record|(^|[^[:alnum:]_.-])rec[[:space:]]|ffmpeg[^|;&]*-f[[:space:]]+(pulse|alsa|pipewire)|(press|presslike|pressin)[[:space:]][^|;&]*(join|unmute|record|microphone) :: block
trigger: tool :: ^mcp__.*__(find|computer|type|click|left_click|form_input)$ :: "(query|text)":"[^"]*(join|unmute|microphone|mikrofoni|liity) :: block
trigger: prompt :: (^|[^[:alpha:]])(mic|mics|[[:alpha:]]*mikki|[[:alpha:]]*mikrofoni|microphone|voice|huddle|puhelu|puhelun|puheluun|recording|nauhoita|nauhoitus|speech|whisper|dictate|dictation|sanelu|sanella)([^[:alpha:]]|$)|(voice|video|audio|group|zoom|teams|discord|slack) ?calls?|google meet|meet\.google
trigger: prompt :: (^|[^[:alpha:]])(fart(s|ed|ing)?|pier(u|ut|ua|uja|in|aisin|en|eskel[a-zäö]*))([^[:alpha:]]|$)
trigger: tool :: ^Bash$ :: set-default-source|easyeffects|wireplumber|pipewire\.conf\.d :: context
trigger: reply :: (^|[^[:alpha:]])(dictate|dictation|dictating|push-to-talk|voice input|sanelu|sanella)([^[:alpha:]]|$)
---

# Microphones

- Voice is for a walk, not for the desk: "i will not to do dictation its slow and i cant do that i
  work with other people around me" [2026-11-23], said after a reply ranked push-to-talk dictation
  among the ideas worth building, then "can i just walk with only my iphone and tell it to maybe run
  some things" [2026-12-29], asked after a podcast whose guests talk to Claude on walks. Claude's
  reading: no reply suggests dictation, voice input or a tool built on them for work at a computer,
  and one may for when the user is out with only the iPhone.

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
- A step that has the user pick up a microphone, such as taking it out of its place to see the
  colour of its light, is given only for what the computer cannot tell. Whether it is connected and
  sends sound is read there first, such as from the load of the program that listens to it or the
  state its receiver reports. Handling it can make sounds of its own, so a test of what the
  microphone hears leaves out the minutes around such a step: "i always have to take it out to check
  the light" [2026-12-29], said after several replies in a row told the user to keep a chair
  microphone in place and to check its light.
- In a test where the user tells the session each time something happens, such as a sound a detector
  should catch, no reply or closing question asks whether it has happened yet or whether one logged
  event was real: "only if i said so" [2026-12-30], said after a reply asked again whether there had
  been one, though an earlier one had promised to stop asking. A closing question is then about
  something else, such as a choice the test's result puts to the user. An event they did not report
  counts as unreported, never as a false alarm, until they have heard its recording: "at least a and
  e sound like farts" [2026-12-30], said on hearing eight clips a reply had counted as false alarms
  one and all. Claude's reading: where there are recordings, the user hears them before a reply
  rests a setting, such as a loudness limit, on how many false alarms it stops.
- A prompt that only reports such an event, such as "farted", is a report for that test in whichever
  session the user types it, a new one's first prompt included: "what. shouldnt you be listening"
  [2026-12-30], said after a new session took one for a joke. Claude's reading: before its reply the
  session reads the test's handoff note, for the chair microphone
  `~/.claude/archive/pierumikki/handoff.md`, and the detector's log around the prompt's time. The
  reply says whether the log holds the event, and the session adds that to the note.
- A prompt that says no more than "farted" also saves the chair microphone's last 2 minutes: "Yes,
  save them" [2026-12-30], the answer to "Shall I have pierumikki save the last 2 minutes of chair
  mic sound each time you write farted?". The hook `~/.claude/hooks/fart-report.sh` does it on the
  computer that runs the detector and names the file. Claude's reading: the session reads the
  `.tsv` beside it for the levels and scores near the end, says why the detector missed the sound
  or that it caught it, and writes both into the test's note. The yes covers that word alone, so no
  session sends the signal itself. The recordings hold the user's talk, so they stay in the
  detector's folder on that computer, never in a synced folder, a repository or a request to a
  service, and are deleted only on the user's word.
