# Changelog

## [3.33.8] — 2026-12-17

### Added

- **Revert on unplug.** The v3.33.7 audio hotplug watcher now remembers the
  mic/speaker each auto-switch replaced. When the auto-switched device is
  unplugged it goes back to that one (A→B→C reverts to B, then A); if the
  saved device is gone too it falls back to the previous first-remaining
  behaviour. Verified live on the Mac with a USB headset (speaker back to
  Multi-Output Device).
- The watcher tracks the in-use device by **name**, not PortAudio index —
  its own PortAudio reinit renumbers devices mid-tick, which first recorded
  the wrong "previous" speaker. Both previous devices are snapshotted at the
  top of each tick, before any reinit. A manual pick on the Calibrate page
  updates the tracked name, so hand-picked devices are never reverted away
  from. A new `Av-hotplug: unplugged …` log line names whatever disappeared.
- `LG ULTRAWIDE` stays excluded as a speaker (`INVALID_OUTPUT_DEVICES`).

## [3.33.7] — 2026-12-17

Ported from the Pi fork's v3.33.7 — adapted, not cherry-picked: PortAudio
device indices instead of PipeWire source/sink names, `_switch_mic_stream`'s
live hot-swap instead of a daemon restart, `_query_devices_fresh()` instead
of `pactl` for ground-truth enumeration (PortAudio's own in-process device
cache misses hot-plugged devices). **Not yet verified on real Mac
hardware** — only static-checked here (`py_compile` + `ruff --select
F821,E9`); `sounddevice`/CoreAudio can't be exercised from the Pi this was
written on. Needs a real boot on the Mac before being trusted.

### Added

- **Auto-switch mic/speaker to the newest device.** A new background
  thread (`_av_hotplug_watcher`, polling every 3s via the same
  `session_ref` the radio hotplug watcher already uses) redirects the
  active mic/speaker the moment a genuinely new device appears — no manual
  Calibrate-page click needed. Debounced across two consecutive polls so a
  flaky enumeration blip can't trigger a stream swap; falls back
  automatically if the device currently in use disconnects. Excludes
  BlackHole (pure loopback, not a mic), `INVALID_OUTPUT_DEVICES` (reports
  channels but doesn't actually play audio), and the radio interface
  (still owned exclusively by `_radio_hotplug_watcher`).
- New `_auto_switch_mic()`/`_auto_switch_speaker()` helpers wrap the same
  underlying calls the manual `/device-set` HTTP handler already uses
  (`_resolve_device_by_name` + PortAudio reinit-if-needed,
  `_switch_mic_stream`, `_apply_device_cal`, `_save_device_prefs`), so
  hotplug-driven and human-driven switches behave identically.

## [3.33.6] — 2026-12-17

Version-lock bump only — no functional change here. Pi 3.33.6 ports this
fork's own per-device voice profiles (shipped here at v3.8.0) to the Pi
fork, which had been stuck on its original fixed mic/radio two-profile
split since then. Not applicable on this side.

## [3.33.5] — 2026-12-16

Version-locked with the Pi fork (the `/widget` page is shared code).

### Added

- **Widget shows the live transcription while monitoring.** `/widget-state`
  gains `live` (`{text, who}`), the open Monitor turn's partial transcript from
  the same source as the dashboard's live box. The collapsed one-line bar shows
  it in green with the newest words visible (right-anchored, ellipsis clips the
  old start); the expanded view gets a green live box above the log. Once the
  turn lands in the log the text is white again. Previously the bar only showed
  the last finished line. Restart the widget (Widget: Off/On) after updating —
  its web view keeps the old page JS across daemon restarts.

## [3.33.4] — 2026-12-15

Version-locked with the Pi fork (the `/widget` page is shared code).

### Fixed

- **Widget text overlapped when the card was short.** The text area was a
  flex column whose rows could shrink below their wrapped text height, so the
  transcript, read-along and system lines printed over each other. Rows now
  keep their natural height and the area scrolls. The read-along box has a
  solid background, wraps to 3 lines, and is pinned (`position:sticky`) at the
  top of the text area, so scrolled text slides under it and is hidden instead
  of overprinted.

## [3.33.3] — 2026-12-15

Version-locked with the Pi fork. No functional change on the Mac: the Pi's
v3.33.3 added a dashboard header link to `/widget`, which this fork already
covers with the richer **Widget: On/Off** button (native floating window +
LaunchAgent, v3.33.0). The Pi never had a v3.33.2, so none exists here either.

## [3.33.1] — 2026-12-14

Version-locked with the Pi fork, which ships the widget page and the Stop fix
from this release (3.33.0 was Mac-only).

### Fixed

- **Widget showed a blank "Zeebot:" line.** The daemon logs an empty agent
  entry to clear the "thinking…" counter (on Stop, and when speech begins);
  `_widget_state` picked it as the latest line. Empty entries are now skipped.

## [3.33.0] — 2026-12-14

Version-locked with the Pi fork. The `/widget` page and the Stop fix are
ported there; the native window and its dashboard button are macOS-only.

### Added

- **Always-on-top floating widget.** The portal no longer has to stay open in a
  browser tab. `/widget` serves a compact page (state pill, mic-level bar,
  latest transcript line, latest system message, live read-along sentence, and
  Wake/Sleep, Monitor, Owner-only, Stop/Continue/Replay/Cancel buttons) fed by a
  new small `/widget-state` JSON endpoint. State naming is shared with the
  dashboard via the new `_state_name()`. The page works from any browser and
  against either fork.
- **`widget/` — native macOS shell** (`RTTWidget.swift`, built by `build.sh`
  with `swiftc` alone, no Xcode). A borderless floating `NSPanel` hosting a
  `WKWebView`: above all windows and full-screen apps, on every Space, no Dock
  icon, never steals focus. Drag anywhere; resize from the bottom-right grip;
  collapse to a one-line bar that still shows a Stop button while RTT is
  speaking or thinking. Position, size and collapsed state persist across
  restarts and reboots; if the saved spot is off every screen (unplugged
  monitor) it is pulled back onto the main one. **⌃⌥R** shows/hides it, a
  menu-bar item offers Show/Hide, Open Full Portal, Quit. A second copy exits.
  `--url` / `$RTT_WIDGET_URL` points it at another daemon (e.g. the Pi).
- **Login startup + dashboard toggle.** `widget/rtt-widget-ctl.sh
  status|enable|disable` installs/removes the `ai.openclaw.rttwidget`
  LaunchAgent (`disable` also sets launchd's disabled flag so it stays off
  across reboots). A **Widget: On/Off** button next to "Newest first" on the
  dashboard drives it through `/widget/toggle`.

### Fixed

- **Stop now also stops the OpenClaw run.** `/interrupt` (the dashboard and
  widget Stop) only cancelled the daemon's local waiting task and TTS; the
  gateway kept executing, so a mis-heard command still ran. It now sends
  `chat.abort` for the in-flight voice run(s) (`GatewayClient._voice_runs`,
  `abort_voice_runs()`). Aborts per `runId`, so meeting helper sessions and
  other channels' work on the same session are left alone. The run set is
  snapshotted before the local task is cancelled (its cleanup forgets the id).
  Verified against the live gateway: ack `aborted: true`, run state `aborted`,
  no further output. The dashboard shows "<agent>'s task stopped." or a
  failure note.

## [3.32.0] — 2026-12-02

Version-locked with the Pi fork (same changes, adapted to its idioms).

### Added

- **Meeting notes survive a closed RTT, a daemon restart or a reboot.** The
  transcript, speaker names, per-segment summaries and the whole-meeting summary
  are autosaved every 5 s (only when something changed) to
  `~/.openclaw/workspace/rtt_meeting_state.json` (mode 0600, atomic write) and
  reloaded at startup; a final save also runs at exit. Only the **New meeting**
  button deletes the file. Previously `MEETING_LOG` lived only in memory, so a
  restart lost the meeting. The turn being spoken at the moment of a crash is the
  only thing not captured. Helpers: `_meeting_state_save` / `_restore` /
  `_delete`, `_meeting_state_saver`.
- **Archived meeting sessions are restored automatically.** OpenClaw archives
  sessions left idle (`session.maintenance.archiveDashboardAfter`, 7 d), after
  which `chat.send` refuses with `Session "..." is archived. Restore it before
  starting new work.` — every Optimize batch then failed instantly. New
  `GatewayClient.ensure_session_active()` (via `sessions.describe` +
  `sessions.patch archived:false`) runs at the start of every Optimize run, and
  before the live punctuation and speaker-name passes (throttled to once per
  `SESSION_CHECK_SECS` = 10 min). A session that doesn't exist yet is left alone.

### Fixed

- **Optimize reported every failure as "timed out".** The dashboard message now
  carries the real reason (the gateway's own message, or "timed out" for a real
  timeout), e.g. `3 part(s) failed: Session "..." is archived...`. The button
  shows ⚠ instead of ✓ when parts failed, and a run where nothing worked is
  reported as failed rather than "Optimized".
- **Optimize could not outlast OpenClaw's agent run limit.** The per-request wait
  `MEETING_OPT_TIMEOUT_S` was 240 s while `agents.defaults.timeoutSeconds` in
  `openclaw.json` was 180 s, so a large chunk of a 2-hour meeting was killed at
  180 s. `MEETING_OPT_TIMEOUT_S` is now 600 s; raise
  `agents.defaults.timeoutSeconds` to match (`openclaw config set
  agents.defaults.timeoutSeconds 600`).

## [3.31.5] — 2026-11-21

### Changed

- **Software Vol is now on a dB scale.** The dashboard position (1–100) maps to
  0 dB … about −40 dB, so each +/− step of 10 is ~4 dB and sounds evenly spaced
  (the old linear steps did almost nothing in the top half and jumped 20 dB at
  the bottom). `_cal_sw_volume` and the saved `sw_vol` stay linear gains, so
  existing calibrations keep their exact loudness — only the displayed
  percentage and the step size changed (linear 0.7 now reads 92%, 0.2 reads 65%).
  Helpers: `_sw_gain_to_pos` / `_sw_pos_to_gain`, `SW_DB_RANGE`.
- **Removed the "Eff" (effective volume) readout** from the status panel and
  speaker-calibration table; a product of percentages is meaningless on a log
  scale. Audio gain is unchanged.

### Fixed

- **/speak readout cut off at the start.** A `replace` stream event arriving
  while a `/speak` readout owned the turn called `StreamingSpeaker.reset()`,
  which armed `_http_interrupt` and stopped the readout that had just begun
  (whole reply parked behind Continue). `reset()` now takes `cut_playback`;
  the `replace` handler passes `False` when `_speak_used_this_turn` is set.

Version-lock bump with the Pi fork (same changes ported, adapted to its idioms).

## [3.31.4] — 2026-11-20

### Added

- **Bare `"<name> sleep"` voice phrase** now puts the agent to sleep, alongside
  `"<name> go to sleep"` (exact match only). Ported from the Pi fork (PR #1),
  which also carries a CLAUDE.md note and no other functional change here —
  its active-state wake-phrase and timeout read-along fixes were already
  present on Mac.

## [3.31.3] — 2026-11-20

### Changed

- **Mac installer now builds the mic-permission wrapper unconditionally** —
  `RealTimeTalk-install-mac.sh` §5.6 no longer asks "Build the wrapper? [Y/n]".
  It builds `RealTimeTalk.app` (or keeps an existing one) and wires the
  LaunchAgent to it; a failed build now stops the install instead of silently
  falling back to a bare `python3` LaunchAgent. New `--no-wrapper` flag skips
  it (not recommended — mic access may not prompt or persist). `DEPLOYMENT.md`
  §5 updated. The Pi fork has no wrapper; bumped to 3.31.3 for version lock
  only.

## [3.31.2] — 2026-11-20

### Changed

- **RealTimeTalk.app icon** — the wrapper's icon (`assets/RealTimeTalk-icon.svg`)
  now uses the five-bar voice icon from the dashboard logo, sky blue on the
  existing dark navy squircle, instead of the two arcs and dot. Rebuilt with
  `RealTimeTalk-build-wrapper-mac.sh`. The Pi fork has no app wrapper; bumped
  to 3.31.2 for version lock only.

## [3.31.1] — 2026-11-20

### Changed

- **Dashboard header logo** — the plain "● RealTimeTalk" title is now a logo:
  a five-bar voice icon, REALTIMETALK in capitals with R, T and T enlarged in
  sky blue, and the version number (from `__version__`) in small type at the
  end. Mirrored on the Pi fork (v3.31.1).

## [3.31.0] — 2026-11-20

### Added

- **Per-input-device mic noise gate** — the gate is now saved per input device
  (`~/.openclaw/workspace/mic_gate_store.json`) whenever it is set (slider,
  Auto-calibrate, voice calibration, startup measurement) and restored whenever
  the mic stream switches (Audio Devices picker, AIOC hotplug auto-enable,
  Radio Mode off). Startup reuses a saved gate for the current mic instead of
  re-measuring every boot. A mic with no saved gate keeps the current gate and
  shows a "New mic … has no saved noise gate" notice on the Calibration page
  with **Calibrate now** / **Keep N** buttons. Not ported to the Pi fork: its
  WebRTC AGC path uses a fixed `AGC_MIC_GATE` for every mic, so there is no
  per-mic gate to restore.
- **RTT-Config opens Terminal** with the command pre-typed (zsh `vared`), so
  only Enter is needed; falls back to the copy panel for remote browsers.
  Mac-only — the Pi is headless/SSH.

### Changed

- **Radio buttons only show when a radio is connected** — the whole radio row
  (Radio, Radio Listen, EchoTest, DTMF) is hidden unless the AIOC is present
  (or Radio Mode is on) and appears/disappears live via the status poll. On
  the Mac the check uses the hotplug watcher's serial state, not sounddevice's
  per-process device cache, which goes stale on unplug. The row is a single
  non-wrapping line. Ported to the Pi fork (v3.31.0, `find_radio_port()`).
- **"Monitor" renamed "Radio Listen"** (button and Speakers table column; the
  column is omitted when no radio is present) — the DTMF "monitoring" wake
  mode is a different feature. Ported to Pi.
- **Cal mode is now one toggle button** (Speaker / Headset, ✎ when manually
  overridden) replacing the Headset / Speaker / Auto buttons. Ported to Pi.
- **Volume labels**: Vol → System Vol, SW → Software Vol (Sys Vol / SW Vol in
  the top panel). Ported to Pi.

## [3.30.5] — 2026-11-18

### Fixed

- **Daemon no longer dies if the gateway is slow to start at boot** — the
  startup `gw.connect()` retry loop only caught refused connections/`OSError`,
  so a websocket opening-handshake timeout (gateway process up but not yet
  answering, as happens right after a reboot) raised an uncaught
  `TimeoutError`, the daemon exited 1, and the LaunchAgent (`KeepAlive` on
  `Crashed` only) never restarted it. The loop now also retries on
  `asyncio.TimeoutError` and `websockets.exceptions.WebSocketException`.
  Confirmed live on the Mac mini after a reboot. Ported to the Pi fork
  (v3.30.5) with the same loop.

## [3.30.4] — 2026-11-18

### Changed

- **Calibration page button layout regrouped** — RTT-Config moved onto the
  same row as Voice ID/Headset/Speaker/Auto mode; Radio, Monitor, EchoTest
  and DTMF buttons (everything radio-related) now sit together in their own
  single non-wrapping row below, whether Radio Mode is on or off. Ported from
  the Pi fork (v3.30.4) to match its layout.

## [3.30.3] — 2026-11-18

### Fixed

- **Play Test could stack multiple overlapping test-audio playbacks.**
  Clicking `/speaker-cal/loop-start` more than once spawned a new thread each
  time with no check for one already running — each opened its own
  `sd.OutputStream` under the (briefly-held) `_audio_open_lock`, so multiple
  streams played concurrently sharing one `_headset_cal_loop` stop flag.
  Ported from the Pi fork (v3.30.4), adapted to this fork's
  `sd.OutputStream`-callback loop instead of a subprocess: a generation token
  (`_headset_cal_gen`, bumped on every start/stop) plus a new
  `_headset_cal_stream` reference let a new loop-start stop the previous
  stream immediately and invalidate the old thread's loop condition before
  starting fresh, with a compare-and-clear guard to avoid a narrow
  clobbering race between an old thread's cleanup and a new thread's stream
  reference.

## [3.30.2] — 2026-11-17

### Changed

- **The custom extend/shorten input moved onto the same row as the countdown
  and presets** (was its own line below) — "⏳ Auto-sleep in MM:SS ⏪ -10 min
  +5 min +10 min − [n] min +" all in one `.mp` row.

## [3.30.1] — 2026-11-17

### Added

- **Meeting Notes auto-sleep countdown can now be revised down, not just
  extended.** A "-10 min" preset sits alongside "+5 min"/"+10 min", and a
  custom `[−] [minutes] [+]` control lets you type any number of minutes and
  push the deadline either direction. `/meeting/extend?secs=N` now accepts
  negative `N` (clamped to ±3600s) and logs "Meeting shortened by X min" vs
  "...extended by X min" accordingly — same additive-against-current-deadline
  math as before, just signed.

## [3.30.0] — 2026-11-17

### Added

- **Meeting Notes panel shows a live auto-sleep countdown with manual extend
  buttons.** While Monitoring, the dashboard now displays "⏳ Auto-sleep in
  MM:SS" (turns amber under 60s) plus "+5 min" / "+10 min" buttons, so you can
  see a meeting is about to get cut off and extend it before it happens,
  instead of discovering afterward that it stopped. New `/meeting/extend?secs=N`
  endpoint adds `N` seconds to the *current* deadline (not a flat reset), so
  repeated clicks stack.

### Fixed

- **Waking directly into Monitoring from Sleeping Mode (`/monitor/start` or
  the dashboard's Monitor button while asleep) no longer immediately
  re-triggers auto-sleep.** The idle clock (`_last_interaction`) wasn't reset
  when `_pending_monitor_wake` was consumed in `main()`, so after any sleep
  longer than `AUTO_SLEEP_SECS` (10 min), the very next wake-into-Monitoring
  disconnected again within seconds — confirmed live: a session asleep since
  12:43 woke into Monitoring at 13:11:42 and auto-slept again at 13:12:13,
  logging "idle 39 min" (the gap since the *pre-sleep* last utterance, not
  since the wake). Now resets to "now" at the point the new session actually
  starts.

## [3.29.9] — 2026-11-13

### Changed

- **"Call audio" is now "Mixed Input".** The Meeting Notes dropdown, its tooltip,
  log lines and the docs say what it does — mixes a second input with the mic
  input. The saved preference key (`call_audio_device_name`) and the
  `/call-audio` endpoints are unchanged.

### Fixed

- **Mixed Input can no longer double the mic input.** If the Mixed Input device is
  also the mic input (e.g. BlackHole 2ch chosen as the microphone for a pure
  loopback), it is **greyed out** in the dropdown (`… (is the mic input)`), the
  daemon refuses to open it a second time (`not mixed (would double)`), and the
  mix is re-evaluated whenever the mic input changes (closes if they now match,
  reopens when you switch back to a real mic). `/call-audio` also reports `input`.
- **An optional Mixed Input can no longer hang session start.** It opens in a
  background thread with a 10 s limit (`MIXED_INPUT_OPEN_TIMEOUT_S`); on timeout
  the session carries on mic-only (`Mixed Input open timed out`). A thread stuck
  in CoreAudio can't be cancelled and keeps `_audio_open_lock` until it returns —
  Restart clears it. (Seen live: transcription stalled at "listening…" with the
  Mixed Input set to a headset whose output side was in the Multi-Output Device.)

### Documentation

- DEPLOYMENT.md §7.5 / README: the Multi-Output Device **must include BlackHole**
  to create the loopback; BlackHole is both an input and an output but cannot mix
  (RTT mixes in software); the two setups — **A. Mixed** (real mic + Mixed Input
  = BlackHole) and **B. Pure loopback** (microphone = BlackHole, Mixed Input
  greyed out, Owner-only/Enroll not applicable); the Primary Device /
  Drift Correction note; the ⬇ Newest first / ⬆ Newest last log button;
  troubleshooting rows for the stall and for doubling.
- Pi fork v3.29.9 carries only the rename (its Mixed Input is untested).

## [3.29.8] — 2026-11-13

### Added

- **Log order toggle.** A new header button (`⬇ Newest first` / `⬆ Newest last`)
  flips the dashboard log between newest-on-top and a normal-document order with
  the newest at the bottom. The choice is remembered per browser
  (`localStorage`); in newest-last mode the view follows new lines only while
  you are already at the bottom. The "Main points" block stays on top with its
  speakers in first-to-last order. The server still renders newest-first; the
  page does the flip. The .md export is unchanged.

### Fixed

- **No false "Owner-only… accepting ALL speakers" banner while Monitoring.**
  Owner-only is a Wake-mode gate; Monitoring records everyone and never routes
  to the agent, so the banner (and its Enroll link) is suppressed.
  It is also suppressed for BlackHole (loopback) inputs, which carry speaker
  audio rather than a person.
- **Changing the device while RTT is speaking could wedge audio.** `/device-set`
  now interrupts TTS and waits for `speak()` to unwind before touching any
  stream (refused with a "press Stop" message if it won't stop), and
  `_switch_mic_stream` closes the old mic stream under `_audio_open_lock`.
- Cross-reference: Pi fork v3.29.8 carries the toggle and banner fix (no device-switch change: Pi switches via pactl, no PortAudio streams).

## [3.29.7] — 2026-10-23

### Fixed

- **A false "Hey Jarvis" no longer ends Monitoring.** When a mis-heard wake
  phrase started the confirmation countdown and it ran out, the daemon went to
  sleep and switched Monitoring off mid-meeting. If Monitoring is on and
  someone has spoken in the last 30 s, the false wake is now dropped
  ("False wake ignored — Monitoring continues") and notes carry on. With no
  speech for 30 s the old behaviour (sleep) still applies.

## [3.29.6] — 2026-10-22

### Added

- **Optimize can be postponed or stopped.** While it runs, `⏸ Later` pauses it
  after the request in flight (it resumes by itself once the meeting is idle —
  Monitoring off or 30 s without speech — or on `▶ Resume`), and `⏹ Stop`
  abandons it at once, keeping the corrections and speaker points already made.
- **Speaker main points are grouped at the top of the log**: one block,
  "✨ Main points", in order of appearance (first speaker at the bottom,
  newest-first like the log), instead of rows between the speaker lines.

### Fixed

- **Optimize no longer dies on a long meeting.** A big edit request outlived the
  90 s voice-chat limit and the whole run failed with an empty `TimeoutError`.
  Requests now get 240 s and are smaller (~3,500 chars); a timed-out batch is
  split in half and retried once, a failed whole-meeting summary no longer
  discards the corrections, and failures name their type.
- **Speaker-name review fired constantly** (51 times in one session on phrases
  like "我是"): it now runs only for a speaker with no name yet, at most every
  30 s, and not while Optimize is working.
- **New meeting now clears the meeting lines from the dashboard log** (it only
  cleared the notes), and stops a running Optimize.

## [3.29.5] — 2026-10-22

### Added

- **Call audio (BlackHole): mix the mic with computer audio for Muse.** While
  Monitoring, a loopback input (`Call audio` selector in Meeting Notes) is
  mixed with the microphone before the gate/NS chain, so Zoom/Meet/Teams or
  YouTube audio and your own voice reach the transcriber digitally instead of
  through the room. Defaults to **BlackHole 2ch** when installed; "off" is
  remembered (`device_prefs.json` → `call_audio_device_name`). Installer step
  1.5 offers `brew install --cask blackhole-2ch`; README and DEPLOYMENT §7.5
  document the Multi-Output Device setup, verification and troubleshooting.
- **Optimize progress in the live box**: step, batch, progress bar, counts
  (lines, segments, corrections, speaker points, meeting summary, summary
  language) and example corrections, kept ~25 s after it finishes.
- **Unpunctuated speech is punctuated.** The live box pushes to the log at
  ~3 lines even with no full stops (clause break, else a word boundary), and
  OpenClaw then adds punctuation and sentence breaks to those lines without
  changing any word (words-only check; raw text kept).
- **Sentence re-flow**: an opening fragment that continues the previous line is
  moved onto its end and lower-cased, so lines start at sentence starts.
- Proper English capitalization on every line (sentence starts, "I").

### Changed

- Meeting Notes panel: one-line button row (✨ Optimize · EN · 中文 · 🔎 Names ·
  ⬇ .md · Call audio · New meeting), a short parenthetical beside the title
  instead of the intro paragraph.
- Optimize notes can be pressed again at any time (v3.29.4 behaviour kept).

### Fixed

- `/call-audio` routes were unreachable (registered under `/meeting/`).

## [3.29.4] — 2026-10-22

### Changed

- **Optimize notes can be pressed again at any time.** Each press redoes the
  corrections, segment summaries and whole-meeting summary with the current
  settings, so changing the English / 中文 toggles (or just retrying)
  regenerates the summary instead of answering "Nothing new". Toggling
  changes the button label to "settings changed, press to regenerate".
  Earlier summaries are replaced, not kept alongside.

## [3.29.3] — 2026-10-22

### Added

- **Notes optimizer** (`✨ Optimize notes` in the Meeting Notes panel).
  OpenClaw re-reads the transcript, corrects recognition errors from context
  (originals kept in `entry["orig"]`), and writes a one-sentence main point
  for each speaker segment — a segment ends at a speaker change or a pause
  over 10 s (measured from speech start/end). Summaries show between
  segments in the log in their own font. English / 中文 toggles pick the
  summary language(s); both on = both, both off = as spoken.
- **Whole-meeting summary at the top of the `.md` download**: date, time,
  duration, participants (lines + speaking time), languages, then overview,
  key concepts, key facts, decisions, action items, open questions (written
  by OpenClaw at the end of an Optimize run; chunked + merged for long
  meetings). Download is `.md` only.
- **Agent-assisted speaker naming**: "this is Sarah", "I'm Dr. Lee",
  "我是小王" etc. trigger a review by OpenClaw (own session, tool-free,
  transcript treated as data) that names the speaker label; `🔎 Identify
  names` runs it on demand. Typed names always win.
- Live box shows at most 5 lines; once a turn grows long, its finished
  sentences (`.` `?` `!` `。` `？` `！`) move to the log (as "Speaker …", labelled
  when the turn ends) and the box keeps only the unfinished tail.

### Changed

- A turn that Muse closes mid-sentence no longer becomes its own log line:
  the unfinished tail is carried into the same speaker's next turn (7 s
  limit), so log lines end at full stops.
- Live box hides when Monitoring is off.

## [3.29.2] — 2026-10-22

### Added

- **Auto-naming speakers.** Self-introductions ("my name is Victor",
  "我的名字是Victor", "call me …", "我叫…") rename the speaker label to the
  heard name; a manual rename always wins.
- Live box (`#mtx`) shows only the current turn, prefixed with the speaker
  (`Speaker …` until Muse sends the label at turn end).

### Changed

- **Monitoring never gates or routes.** The owner-voice check is skipped and
  nothing is passed to the agent while Monitoring; any voice is transcribed.
- Live box hides when Monitoring is off.
- Mic-gate calibration is robust: the loudest 20% of blocks are dropped
  before taking 1.5x the max, and a startup gate more than 3x the last good
  one is rejected (last good kept in `rtt_gate_state.json`). Fixes a
  speech-inflated gate (1254) that blanked transcription.
- Logs `Muse turn N closed — speaker events this turn` and the Muse mode on
  connect.

## [3.29.1] — 2026-10-22

### Fixed

- **Meeting notes appeared only after a whole turn ended, several seconds
  late, then up to 3 s more.** Measured against the real Muse API with a
  paced two-voice clip: Muse emits partial (cumulative) text ~0.1-0.3 s
  behind the speech and the turn's `speaker` label ~0.5 s after the last
  word — but the daemon ignored every partial and the dashboard polled every
  3 s, so a 17 s turn showed up ~17-20 s late. Now partials feed a live line
  (`MEETING_LIVE`) and a new `#mtx` transcript box polls
  `/meeting/live?since=N` every 300 ms (finalized lines, the live partial,
  and the speaker-name map so renames apply instantly).
- **Speaker label could attach to the wrong turn.** It was bound to "the
  latest speechStart"; Muse emits `speaker` just before its turn's
  `speechEnd`, and turns may overlap, so a next turn that had already opened
  stole the label. Now bound at `speechEnd` by `turnId`.

### Notes

- Measured, not assumed: Muse itself splits turns and labels speakers
  correctly with no pause between them (A,B,A,B,A on five back-to-back
  clips), and running the same clips through this daemon's gate +
  WebRTC + resample chain did not change the labels. The speaker label
  can't appear mid-sentence — Muse resolves it at the end of the turn — so
  the live line shows text first and the name attaches when the turn closes.
- Not fixed / unverified: in a live session every voice (including a
  different voice from a speaker/TV) was labelled `A`. Not reproducible
  with synthetic voices, so likely acoustic (far-field, similar voices);
  needs a real two-person test.

## [3.29.0] — 2026-10-22

### Added

- **Monitoring mode is now a meeting note-taker (Muse engine).** Turning
  Monitoring on makes `MuseTranscribeSession` reconnect in Muse's
  `DIARIZATION` mode (the mode is fixed per session, so on/off is applied
  by a reconnect in `_muse_sender`); turning it off reconnects in
  `ENDPOINTING` again, since diarization is not tuned for voice commands.
  `speaker` events are attached to their turn (latest `speechStart`'s
  `turnId`) and delivered with the `speechComplete` text.
- Every monitored utterance goes into a new uncapped `MEETING_LOG`
  (separate from the 40-entry `CONVERSATION_LOG`, and not wiped by "Clear
  Log"). A **Meeting notes** panel on the dashboard (outside `#log`, so the
  3 s refresh can't wipe typing) explains what's happening, asks the user to
  **name each speaker** (`A`, `B`, … — names apply retroactively to the
  whole transcript), and offers **Download .txt / .md** plus **New meeting**.
  Routes: `/meeting/name?label=&name=`, `/meeting/download?fmt=txt|md`,
  `/meeting/clear`. Other STT engines still record notes, but unlabelled,
  and the panel says to switch to Muse for speaker labels.

### Changed

- In Monitoring, voices that fail the owner-only check are now recorded as
  notes (they previously vanished) but still never reach the control-phrase
  checks.
- Diarized monitoring refreshes `_last_interaction`, so auto-sleep no longer
  ends a meeting 10 min in while people are still talking. Plain
  (undiarized) monitoring stays passive and still auto-sleeps.

Verified: meeting store/export, Muse event-to-speaker mapping and the HTTP
routes against a stub; **not yet verified live against the real Muse
API** (reconnect on mode change, real `speaker` event timing). Pi fork:
see its matching entry.

## [3.28.2] — 2026-10-21

### Fixed

- **Rewritten agent answer cut off ~2 s into playback, whole reply parked
  behind Continue (reported live by Victor; seen 3x on 2026-10-21 — 16:36
  on Gemini, 22:55 and 22:59 on Muse, so engine-independent).** When the
  agent restarts its answer (gateway `replace` event), `StreamingSpeaker.reset()`
  arms the global `_http_interrupt` flag to cut any audio that is mid-playback.
  If nothing was playing yet (the usual case — the first draft hadn't produced
  a sentence), nothing consumed the flag; the rewritten answer's first
  sentence then started and the playback loop saw the stale flag and stopped
  it: `HTTP interrupt — stopping TTS (during guard)` / `N/N chars remain for
  Continue`, dashboard stuck on Paused. Whether it fired depended on timing
  (3 of 6 resets today). `reset()` now also sets a new `_reset_armed` marker;
  the new generation's `_playback_worker` clears a reset-armed flag right
  before it plays, while the `/interrupt` route and `StreamingSpeaker.interrupt()`
  clear the marker, so a real Stop is never mistaken for a stale flag.
  Audio that WAS mid-playback at reset time is still cut as before. Regression
  test (reset while idle → new generation must not see the flag; reset then
  Stop → it must) failed before and passes after; not yet confirmed live
  across many real replies.

## [3.28.1] — 2026-10-21

### Changed

- **`RTT-Config.sh` STT menu reordered, per Victor:** Muse is now item [3]
  (was [6]); the old "Both" item becomes **[4] Choose the default STT
  engine** — it sets up any of OpenAI / Gemini / Muse (Enter keeps an
  existing key, empty skips), then asks which configured engine is the
  default (a single configured engine is chosen automatically). The next
  configured engine, in openai → gemini → muse order, is written as the
  fallback. "Keep existing" moves to [5] (still the Enter default) and
  "Skip — TTS-only" to [6]. Picking [1]/[2]/[3] alone now also records the
  other configured engine as fallback via the same rule, so a Gemini + Muse
  setup no longer needs OpenAI to have a fallback. Installer
  (`RealTimeTalk-install-mac.sh` §4 calls the same `run_stt_setup`),
  `DEPLOYMENT.md` (requirements, §3.1 key snippet with `MUSEKEY`, §3.2
  engine list, installer step 4) and README updated to match. Menu logic
  verified with scripted runs against throwaway config files (all-three +
  explicit default, two-of-three + Enter default, single engine, keep,
  skip); the interactive prompts themselves were not exercised on a TTY.

## [3.28.0] — 2026-10-21

### Added

- **Meta Muse Voice Transcribe as the third STT engine** (`--stt-engine muse`,
  or `"provider": "muse"` / `"fallback": "muse"` in `rtt_stt_config.json`).
  New `MuseTranscribeSession` speaks the Meta Model API realtime protocol
  (`wss://api.meta.ai/v1/asr/realtime`, model `muse-voice-transcribe-1.0`):
  bearer token in the first JSON handshake frame (the HTTP Authorization
  header is ignored), wait for the `{"sessionId"}` ack, then raw 24 kHz int16
  mono binary frames — the daemon's native capture rate, so no resampling.
  ENDPOINTING mode: `speechStart` / `speechEnd` / `speechComplete` map onto
  the same `_on_speech_started` / `_on_speech_stopped` / `_on_transcript`
  hooks the OpenAI and Gemini sessions use; partials are ignored. Shared STT
  vocabulary becomes `keywords`; the Gemini language list becomes
  `languageBias` (English, Mandarin Chinese, Korean, Japanese, Spanish,
  Malay). Proactive reconnect at 55 min (server cap is 60), 80 ms silence
  keepalive when idle, `endStream` on shutdown. Key: `talk.providers.muse.apiKey`
  (`load_muse_key()`). Opt-in: with several keys and no configured provider
  the default stays OpenAI. `_resolve_stt_engine()` now takes a third key and
  resolves provider → fallback → only-available-key generically.
- `RTT-Config.sh` STT menu gains "[6] Muse Voice Transcribe".
- Eval tool renamed `test-gemini-transcribe.py` → `Test-STT-Transcribe.py`;
  `--compare --muse` adds Muse as a third engine (key from env
  `MUSE_API_KEY`), WER is scored per character for CJK, and the per-utterance
  table handles any number of engines. First synthetic-clip results (EN + ZH,
  clean TTS audio): all three accurate; Muse's final arrived at about the end
  of the audio vs ~1.2 s (Gemini) / ~1.3-1.7 s (OpenAI) after. Not a
  noisy-room or live-mic result.

## [3.27.14] — 2026-10-10

### Fixed

- **Dashboard banner stuck on "CONFIRMING … back to sleep in 0s" after
  auto-sleep, reported live by Victor.** Same class as the v3.27.11 fix.
  A successful step-2 wake confirmation re-arms `_name_wake_deadline`
  (see the WAKE_PHRASES branch in `_handle_transcript`) but never cleared
  it once the confirmation succeeded; the banner ignores it while Active
  (`not active`), so nothing looked wrong. When the 10-min idle auto-sleep
  then set `_active = False` — also without clearing the deadline — the
  stale, long-expired deadline made `name_wake_pending` true forever.
  Both spots now clear it. The daemon itself was never stuck, only the banner.

## [3.27.13] — 2026-10-10

### Fixed

- **Ported from the Pi fork (confirmed live there 2026-10-10)**: dashboard
  read-along banner stuck on a stale partial reply forever after an agent
  timeout. The `TimeoutError` handler in `_consume_stream` calls
  `speaker.reset()`, which only pauses `_live_speech` (leaves its stale
  text in place) rather than clearing it — correct for the `replace`
  event, which already explicitly clears `_live_speech` itself right
  above and expects a fresh frame momentarily, but wrong for a timeout:
  the turn is abandoned, not restarted, so nothing ever posts that fresh
  frame. The timeout handler now clears `_live_speech[0]` itself too.
- **Ported from the Pi fork (confirmed live there 2026-10-10)**: saying
  the agent's name together with any wake-phrase word (e.g. "up") while
  already Active silently dropped the whole command. `_matches_phrase`'s
  60%-word-overlap fuzzy pass on `WAKE_PHRASES` is only safe when a false
  positive is cheap to recover from — true for Silent/Monitoring→Active,
  which just asks "<Name>?" and self-corrects on a mis-fire, but NOT true
  once already Active: that branch returns immediately with "Yes, I'm
  here." and drops the transcript with no confirmation round-trip and no
  fallback to normal routing. E.g. "Zeebot, can you clean up the..."
  shares 2 of "zeebot wake up"'s 3 words and got swallowed as a redundant
  wake phrase instead of routed. Wake-phrase matching now requires an
  exact substring (`_matches_phrase_exact`) once already Active; the
  fuzzy pass still applies for the Silent/Monitoring→Active transition.

## [3.27.12] — 2026-10-07

### Fixed

- **Multi-agent wake isolation, reported live by Victor**: saying "Hey
  Jarvis" correctly sends every co-located agent into step 1 (shared OWW
  wake word, by design — each then waits to hear its OWN name). But
  saying e.g. "Zeebot wake up" to pick one of them was ALSO sending
  every other agent into its own step-2 "<Name>?" confirmation —
  "Grogu", "Jarvis", etc. all asking to be confirmed off Zeebot's wake
  phrase. Root cause: `_matches_phrase`'s fuzzy pass (word overlap ≥60%
  of a *phrase*'s words) never required the matching agent's own name to
  be one of the overlapping words — "zeebot wake up" vs. Grogu's own
  default phrase "grogu wake up" share 2 of 3 words ("wake", "up"),
  clearing the 60% bar for Grogu too, regardless of whose name was
  actually said. `_matches_phrase` now takes a `require_words` param;
  WAKE_PHRASES' one call site passes this agent's own name, so the fuzzy
  pass still tolerates garbling of the *other* words ("zeebot wake up" →
  "zeebot break up") but can no longer fire on a phrase that never
  mentioned this agent at all. Verified against the real functions (not
  reimplemented copies): "Zeebot wake up" now matches only an agent
  literally named Zeebot, not one named Grogu.
- **Step-2 confirmation no longer accepts a bare "yes"/"ok"/etc. with no
  name**, by the same request: with multiple agents potentially
  mid-confirmation together, a plain affirmative doesn't say which one
  it answers. `_WAKE_CONFIRM_AFFIRM` (a flat set of standalone-acceptable
  phrases) is replaced by `_WAKE_CONFIRM_WORDS`/`_WAKE_CONFIRM_IDIOMS`
  plus a combination check in `_handle_transcript`: accepted replies are
  now the bare agent name alone ("Zeebot"), the name combined with any
  confirmative word/idiom in either order ("Yes Zeebot", "Zeebot yes",
  "Only Zeebot", "Zeebot only", "Zeebot, go ahead", ...), or a repeat of
  the full wake phrase ("Zeebot wake up") — never a bare confirmative
  alone. Verified with the same harness: "yes"/"yeah"/"ok" alone now
  correctly rejected; name+affirm combinations in both orders, "only"
  forms, and the bare name all still accepted.

## [3.27.11] — 2026-10-05

### Fixed

- **Dashboard banner stuck on "CONFIRMING … back to sleep in 0s" forever
  after saying the sleep phrase.** Confirmed live: saying "`<AgentName>`
  go to sleep" correctly disconnects STT and enters Sleeping Mode, but
  the voice-phrase sleep path (unlike the DTMF deep-sleep sequence and
  the HTTP `/sleep` endpoint, both of which already do this) never reset
  `_name_wake_deadline`. The stale deadline — armed by the last "Hey
  Jarvis" wake window — was now in the past, and with `active` false the
  dashboard's `name_wake_pending` check (`_name_wake_deadline and not
  active`, from v3.27.10) stayed true indefinitely, clamped to 0s by
  `max(0, …)`, with nothing left to ever clear it short of the next wake
  cycle re-arming and re-expiring it. The daemon itself was never stuck —
  only the banner. Fixed by clearing `_name_wake_deadline` in the
  SLEEP_PHRASES handler too, matching the other two deep-sleep paths.
  Ported to the Pi fork as its v3.27.11 too (same bug, confirmed
  byte-for-byte identical there before porting).

## [3.27.10] — 2026-10-05

### Fixed

- **The v3.27.9 confirm-countdown banner only showed during step 2
  ("<AgentName>?" asked), never during step 1** (OWW's "Hey Jarvis"
  reconnected to Silent, this agent's own name not yet heard at all) —
  which is the half users actually hit most. Confirmed by re-reading the
  original report: the shared wake word fired, the user said a different
  agent's name ("Grogu"), this agent's own WAKE_PHRASES never matched, so
  `_pending_wake_confirm` never went true and no banner ever appeared —
  even though `_name_wake_deadline` (step 1's own arm) was in fact
  counting down the whole time. Keyed the banner off that deadline
  directly instead of `_pending_wake_confirm` alone, with the message
  text still varying by which half it is. Also fixed the displayed
  number jumping to the full `NAME_WAKE_TIMEOUT` for an instant on every
  3s `/dashboard-frag` poll before the next 500ms client tick corrected
  it — now computed from the live deadline at render time so it starts
  accurate.
- Ported the identical fix to the Pi fork (its own v3.27.10) — same gap
  there, confirmed by reading its actual code before porting.

## [3.27.9] — 2026-10-05

### Fixed

- **A mis-addressed step-2 wake ("<AgentName>?" asked, no valid reply)
  never fell back to Sleep in the ~20s users expect — it lingered in
  Silent (STT connected, API meter running) until the full 10-minute
  idle timeout.** Found live: the shared "Hey Jarvis" picked up someone
  addressing a different agent by name ("Grogu"); the resulting mis-fire
  was correctly detected and logged, but nothing then dropped back to
  Sleep. Root cause: the WAKE_PHRASES branch in `_handle_transcript`
  cleared `_name_wake_deadline` to `0.0` the instant a wake phrase was
  heard, on the assumption that the separate `_WAKE_CONFIRM_TIMEOUT`
  round-trip "takes over" enforcement from there — it doesn't on its
  own: that check only runs *reactively*, when the next transcript
  happens to arrive, so an unanswered confirmation (nobody says anything
  else at all) had no timer watching it either. `_name_wake_watcher`
  (already polling this same deadline every 1s for step 1) now gets it
  re-armed, fresh, at step-2 entry too — one mechanism now covers both
  "never said my name" and "said my name but never confirmed."
- **Pi fork: checked, had the identical bug** — ported and pushed
  separately (its own v3.27.9, github.com/w2ayz/openclaw-RealTimeTalk).

### Added

- **The dashboard now shows a live countdown during step-2 confirmation**,
  by request: a `<AgentName>?`-waiting banner with a `back to sleep in
  Ns if not heard` counter, ticking down every 500ms from
  `NAME_WAKE_TIMEOUT` (reusing the deadline the fix above re-arms) — same
  live-counter pattern the existing "thinking…" duration display already
  uses (`.tctr`), mirrored here as `.cctr`. The state pill also gets a
  new `CONFIRMING` value/color so it's visible at a glance, not just in
  the banner. Resets correctly on every `/dashboard-frag` poll since it's
  driven by an absolute epoch, not an elapsed counter.

## [3.27.8] — 2026-10-05

### Fixed

- **`/calibration` page showed `peak:0` and Auto-calibrate couldn't
  measure anything while Sleeping.** Found live: the only mic consumer
  during Sleeping Mode is `_oww_wakeword_listener`'s own `sd.InputStream`
  callback (wake-word detection), which never wrote to `_mic_level_current`
  — the global both the dashboard's `/levels` SSE meter and `/calibrate/run`
  read from. That global, and `_last_mic_cb` (used by v3.27.7's liveness
  check), are now also updated from the OWW listener's callback — ported
  from the Pi fork, which already did this (`_oww_wakeword_listener`'s `_cb`
  there has fed the meter "so calibration page stays alive during sleep"
  since it was written; confirmed by reading Pi's actual code, not assumed).
  `/calibrate/run`'s sampling is no longer gated on `if sess:` either — it
  now runs unconditionally and relies on v3.27.7's liveness wait, which
  works whether the live callback is the main session's `_mic_cb` (awake)
  or OWW's (asleep). Only the spoken "Noise gate set to N" confirmation
  stays behind `if sess:` (nothing to speak through when there's no
  session) — mirrors Pi's existing `if sess and ...` gate on that same
  announcement. Verified live: woke the daemon, let it auto-sleep, watched
  `/calibration`'s peak reading move with real ambient sound while asleep,
  then called `/calibrate/run` from that state and got a real non-zero
  gate back instead of the old "No active session" 503.
- **Pi fork: no code change** — already had this design; CHANGELOG/version
  bumped to stay in lockstep (see its own entry).

## [3.27.7] — 2026-10-05

### Fixed

- **`/calibrate/run` (the dashboard's manual recalibrate button) could
  measure a false silent room and tank the gate to `MIC_GATE_MIN`.**
  Found live: triggering it right after a wake/reconnect — while the
  session was still mid-handshake to the STT engine — sampled
  `_mic_level_current` for 3s before the mic's `sd.InputStream` callback
  had fired even once, so every sample was its stale zero init value:
  `noise_peak=0 → gate=15`. A gate that low makes the mic "hang open"
  (every ambient sound reads as speech — see the `MIC_GATE_MIN` comment
  this endpoint already clamps to). The handler only ever checked
  `if sess:`, never whether the stream was actually delivering audio.
  Now waits (up to 5s, polling the same `_last_mic_cb` staleness check
  `_watch_mic_stream()`'s hot-plug watchdog already uses) for a mic
  callback within the last second before sampling; returns a 503
  `{"error": ...}` instead of a bogus reading if the stream never comes
  up in time. Dashboard JS (`startMicCal()`) now surfaces that `error`
  field instead of rendering `undefined` into the gate/peak display.
  **Follow-up, not done here**: this bug lives in the HTTP handler shared
  conceptually with the Pi fork if it exposes the same endpoint — the Pi
  repo isn't checked out in this environment to verify/port.

## [3.27.6] — 2026-10-05

### Added

- **Automatic mic gate calibration on every startup**, by request —
  previously the gate only ever changed via an explicit `--calibrate`
  run or the dashboard's manual recalibrate button; otherwise every
  restart used whatever was last baked into the LaunchAgent plist (or
  the compiled-in `MIC_GATE_PEAK = 80` if nobody ever ran either). Now,
  unless `--no-auto-calibrate` is passed, the daemon measures ~2s of
  ambient noise (`calibrate_mic()`, same algorithm as `--calibrate`,
  now with a `verbose=False` mode so it logs instead of printing to a
  terminal nobody's watching) right after device resolution and before
  the real mic stream opens, and uses that instead — deliberately
  overriding even an explicit `--mic-gate`/persisted plist value, since
  the whole point is tracking *current* conditions, not a value frozen
  from whenever someone last calibrated by hand. `--no-auto-calibrate`
  is the escape hatch: skips the measurement and the ~2s startup delay,
  falls back to `--mic-gate`/the compiled-in default exactly as before.
  The existing "noise gate never calibrated" OpenAI warning now only
  fires when auto-calibration was explicitly disabled AND no
  `--mic-gate` was given either — calibrating every boot makes the old
  "never calibrated" framing wrong otherwise.
  **Known trade-off, accepted**: the underlying algorithm takes a single
  ~2s window's peak x1.5 — one bad transient right at boot (a door, a
  bark) could inflate that boot's gate until the next restart. Clamped
  to `[MIC_GATE_MIN, MIC_GATE_MAX]` as before; not otherwise mitigated
  (no averaging across repeats) — revisit if this causes real
  mis-calibrations in practice.

## [3.27.5] — 2026-10-05

### Changed

- **Step-2 wake confirmation tightened to require the agent's own name**,
  by request. Two separate gaps let a bare `"wake up"` (no name at all)
  confirm the wake, which defeats the step-2 gate's whole purpose in a
  multi-agent/multi-listener room:
  - `_WAKE_CONFIRM_AFFIRM` had `"wake up"` and `"wake"` as literal
    accepted strings — removed. Every remaining entry is a plain yes/no
    answer to the `"<AgentName>?"` question (`"yes"`, `"ok"`, `"go
    ahead"`, …), none of which need the name repeated.
  - The `WAKE_PHRASES` repeat-the-phrase path used `_matches_phrase`'s
    fuzzy ≥60%-of-words pass, which let `"wake up"` alone satisfy the
    3-word default phrase `"zeebot wake up"` (2 of 3 words) without
    "zeebot" ever being said. Switched to `_matches_phrase_exact` —
    this check IS the confirmation gate (nothing after it to catch a
    false positive), so it needs the exact-substring semantics
    `_matches_phrase_exact`'s own docstring already prescribes for any
    ungated phrase set, not the fuzzy pass meant for step 1 (safe there
    only because step 1 is itself gated by this step).
  - Also fixed, found while testing the above: `"Yes, Zeebot"` (with the
    comma) didn't match `f"yes {name}"` because the shared `normalized`
    var only strips *trailing* punctuation. The confirmation check now
    uses `_normalize()` (strips all punctuation) for its own comparison.
  - Verified with a standalone harness importing the real module
    constants/functions (not reimplemented copies): `"wake up"` /
    `"wake"` / `"why wake up"` correctly rejected; `"zeebot wake up"` /
    `"zeebot"` / `"yes"` / `"yes, zeebot"` / `"yes zeebot"` /
    `"activate"` / `"please"` / `"go ahead"` all still accepted. Known,
    accepted trade-off: a garbled repeat like `"zeebot break up"` (used
    to fuzzy-match) no longer confirms — bare `"zeebot"` or `"yes"` are
    the robust fallback for noisy audio instead of hoping the whole
    phrase transcribes cleanly twice.

## [3.27.4] — 2026-10-05

### Changed

- **Step-2 wake confirmation now also accepts a bare `"<AgentName>"` or
  `"yes <AgentName>"` reply** (alongside existing `"yes"`/`"ok"`/etc.),
  per request. Required two fixes together, not just a new accepted
  phrase:
  - The "drop bare prompt echoes" filter (meant to catch the STT
    hallucinating its own `TRANSCRIPTION_PROMPT` hint on silence) was
    eating a genuine bare-name confirmation reply *before* it ever
    reached the `_pending_wake_confirm` check — confirmed live: saying
    "Zeebot" back to "Zeebot?" was silently dropped (`log.debug`,
    invisible at default log level), leaving `_pending_wake_confirm`
    stuck `True` and causing the *next* real wake attempt to be consumed
    as a stale timeout instead of registering. Same exemption applied to
    the noise-hallucination filter for the same reason. Both filters stay
    active for everything else — only exempted while a wake confirmation
    is actually pending.
  - The acceptance check itself now also matches
    `TRANSCRIPTION_PROMPT_NORM` (bare agent name) and `f"yes
    {TRANSCRIPTION_PROMPT_NORM}"`, computed from the already
    per-`--agent-name`-rebuilt constant rather than hardcoded into the
    static `_WAKE_CONFIRM_AFFIRM` set, so a custom `--agent-name` gets
    the same two phrases for free.

## [3.27.3] — 2026-10-05

### Changed

- **The daemon now always boots into Sleeping Mode**, regardless of
  whatever was persisted from the previous run. Previously it restored
  `rtt_sleep_state.json`'s last-written value at startup — so a service
  restart (bounce, mic device change, crash recovery) while already
  Active or Silent came back the same way with no re-confirmation at all,
  silently defeating the whole step-1/step-2 wake gate for however long
  until the next deliberate sleep. Removed the now-dead
  `_load_sleep_state` (startup no longer reads the file at all);
  `_save_sleep_state` calls elsewhere are unchanged and still keep the
  file accurate for diagnostics. Matches the Pi fork's intent, though
  confirmed live that fork has the identical restore-on-restart code
  path — see its own v3.27.3 changelog entry.

## [3.27.2] — 2026-10-05

### Fixed

- **Saying "yes" to the step-2 "`<AgentName>`?" confirmation left the
  daemon stuck in Silent** — confirmed live right after v3.27.1 removed
  the owner-voice bypass: `_verify_speaker`'s `SPK_MIN_SECS` (0.8s) floor
  routinely rejects a one-word reply like "yes" as "too short to verify",
  and that gate ran *before* the `_pending_wake_confirm` check — so the
  rejected "yes" never reached the code that would have cleared the flag
  and activated. `_pending_wake_confirm` stayed `True` indefinitely (until
  `_WAKE_CONFIRM_TIMEOUT` lapsed on some later transcript), and nothing
  short enough to pass as a confirmation word could ever get through.
  Fixed by moving the `_pending_wake_confirm` check ahead of the owner-only
  gate's early return: the wake phrase that set the flag already passed
  `_verify_speaker` (the gate still runs first and unconditionally, just no
  longer *blocks* on its own result until after this check), so the
  confirmation reply doesn't need a second, inherently-unreliable
  biometric pass on a one-word utterance.

## [3.27.1] — 2026-10-05

### Fixed

- **Owner-voice verification was bypassing step-2 confirmation entirely** —
  confirmed live: Zeebot went straight to Active off its wake phrase alone
  when the speaker biometrically verified as the owner, with no
  "Zeebot?" reconfirmation ever asked. That bypass (`_owner_only[0] and
  _verification_available(...)` in the `WAKE_PHRASES` branch) predates
  v3.27.0's multi-agent isolation work and defeats it — in a room with
  several agents sharing "Hey Jarvis", the owner's voice being verified
  says nothing about *which* agent they meant to address, which is
  exactly what the name + "<AgentName>?" round-trip exists to pin down.
  Removed the bypass: owner verification still gates who's allowed to
  speak commands at all (`_verify_speaker`, unchanged), but no longer
  skips the confirmation round-trip for this agent's own wake phrase.

## [3.27.0] — 2026-10-05

### Changed

- **Step 2 (Silent→Active) now requires this agent's own name, with a 20s
  deadline, for multi-agent setups sharing "Hey Jarvis" as step 1** — OWW
  has no per-agent wake-word model, so "Hey Jarvis" necessarily wakes
  every agent instance on the box to Silent at once (step 1, unchanged).
  Previously (v3.26.1), `WAKE_PHRASES` also included generic "hey
  jarvis"/"jarvis"/"hej jarvis"/"hay jarvis" entries so a *repeated* "Hey
  Jarvis" could satisfy step 2's confirmation too — meaning any agent that
  woke to Silent could be confirmed Active by a generic utterance that was
  never actually directed at it. Reverted that: `WAKE_PHRASES` now holds
  only this agent's own name-derived phrases (plus the misheard-variant
  and `realtimetalk on`/"real time talk on" entries), both for triggering
  the step-2 prompt and for accepting the "Yes?" confirmation. New
  `NAME_WAKE_TIMEOUT` (20s) + `_name_wake_deadline`/`_name_wake_watcher`:
  `_oww_listener` arms the deadline the moment "Hey Jarvis" wakes this
  agent to Silent; if its own name phrase isn't heard before the deadline,
  it drops straight back to full Sleeping Mode instead of lingering in
  Silent (previously bounded only by the unrelated 10-minute
  `AUTO_SLEEP_SECS` idle timer). Every explicit/authenticated wake path
  (DTMF wake/wake-silent/monitor-on, HTTP `/wake` and `/monitor`) clears
  the deadline instead of being subject to it — the name-check only
  applies to the shared voice-triggered OWW path.
- **Step-2 confirmation prompt changed from generic "Yes?" to
  "`<AgentName>`?"** — e.g. Zeebot now asks "Zeebot?" instead of "Yes?"
  once it hears its own wake phrase. In a multi-agent room this makes it
  audible which agent actually responded, and re-confirms out loud that
  this agent — specifically — is the one being addressed, rather than a
  prompt any agent could equally have spoken.

## [3.26.2] — 2026-10-04

### Fixed

- **Sleep button/phrase were a no-op from Silent mode** — the default
  state on every fresh daemon start (no persisted sleep state), and also
  where you land after OpenWakeWord's step-1 reconnect. Both the HTTP
  `/sleep` handler and the SLEEP_PHRASES voice handler kept their old
  guard (`sess._active or sess._monitoring` / `self._active`) from before
  v3.26.0, when "Sleep" only meant going quiet while staying connected —
  skipping an already-silent session made sense then. Now that Sleep means
  a full STT disconnect, that guard silently blocked the single most
  common case: clicking Sleep (or saying the sleep phrase) while already
  Silent did nothing at all — STT stayed connected, pill stayed SILENT, no
  log line, no feedback. Caught live: asked to restart the daemon, which
  boots into Silent (not Sleeping — confirmed via `/status` and the sleep
  state file, `{"sleeping": false}`), then asked "would clicking Sleep now
  disconnect it?" — answer was no, and testing the code path directly
  confirmed it. Fixed by dropping the active/monitoring requirement
  entirely: any connected session (Active, Silent, or Monitoring — the
  only three reachable from a live STT connection) can now be put to sleep
  from any of them.

## [3.26.1] — 2026-10-04

### Fixed

- **"Hey Jarvis" now also works as the step-2 confirmation when waking
  from Sleeping Mode**, not just as OpenWakeWord's step-1 reconnect
  trigger. `WAKE_PHRASES` was missing `"hey jarvis"` / `"hey jarvis wake
  up"` / `"hej jarvis"` / `"hay jarvis"` / `"jarvis"` entirely — Pi's
  `WAKE_PHRASES` already had all five (its `_build_phrase_sets` docstring
  even says so: "also caught by openwakeword in SLEEP state"), but Mac's
  never did. Since a repeated `WAKE_PHRASES` match is accepted as "yes"
  during `_pending_wake_confirm` (same mechanism "`<agent name>` wake up"
  said twice already used), the fix is purely additive — no new
  confirmation logic, just closing a phrase-list gap that made Mac and Pi
  diverge in practice despite near-identical code. Two-step flow
  unchanged by design (see v3.26.0): full reconnect-to-Active in one
  "Hey Jarvis" was deliberately rejected as a feature request this same
  day, to keep the local wake-word model's false-positive risk from
  reaching Active on its own.

## [3.26.0] — 2026-10-04

### Changed

- **Sleeping Mode: the dashboard Sleep button and the "`<agent name>` go to
  sleep" voice phrase now fully disconnect the STT session** (same as DTMF
  `987`), instead of just going quiet while staying connected (that lighter
  behavior — still billing, still listening — is now only reachable via
  DTMF `321`, unchanged). Both call sites now just set
  `_dtmf_force_deepsleep[0] = True`, reusing `_apply_dtmf_flags`'s existing
  close-the-websocket path (polled by `_send_mic` at least every 0.5s) —
  same pattern `_wake_activate` already used across DTMF and HTTP. Ported
  the equivalent change to the Pi fork in lockstep (same version) — its
  `/sleep` and SLEEP_PHRASES were doing the same old light-sleep thing.

### Added

- **Local OpenWakeWord wake-word detection (`_oww_listener`) covers voice
  wake while fully asleep**, where previously only HTTP `/wake` or DTMF
  could reconnect — the main session's mic capture doesn't exist at all
  during a full STT disconnect, so no cloud phrase-matching was possible.
  Runs a pretrained `hey_jarvis` ONNX model (no API key, no network) on its
  own short-lived `sd.InputStream`, strictly sequential with the main
  session's mic stream (only opens while `_is_sleeping` and no session owns
  the device — unlike the Pi fork, which keeps its OWW listener running
  continuously the whole time the daemon is up, concurrent with the main
  capture stream; PipeWire supports that multi-client, CoreAudio/PortAudio
  on this USB device does not, confirmed by this fork's existing
  single-consumer mic design elsewhere). Detection wakes to **Silent only**
  (reconnects STT, same as any wake with no `_wake_activate`) — never
  straight to Active; the user still has to say "`<agent name>` wake up"
  once reconnected, going through the normal wake-phrase + "Yes?"
  confirmation. This matches the Pi fork's own design exactly, found
  *after* building an independent (worse) design here first — see note
  below. Threshold `0.60`, also matching Pi, raised from openwakeword's
  library default of `0.50` after Pi logged a real false positive from
  ambient conversation (Pi commit `7dd503c`, 2026-05-30) — not re-tuned
  independently here. New dependency: `openwakeword` (see
  `requirements.txt`); models fetched once via
  `openwakeword.utils.download_models()` (now part of the installer).

  **Build note:** the Pi fork already had its own independent OpenWakeWord
  integration before any of this — missed entirely before writing the
  first version of this entry, because only Pi's recent commit log was
  checked, not its actual code (the OWW work predates the commits looked
  at). First Mac version activated straight to Active on a bare "Hey
  Jarvis" via a dedicated confirm task; reworked to match Pi's
  wake-to-Silent design once this was caught, which is also simply less
  code. Separately, the dashboard Sleep button's hint text had a real bug
  from writing this without reference to Pi: it embedded literal
  `"Hey Jarvis"` (with literal double quotes) inside an already
  double-quoted `data-hint="..."` HTML attribute, silently truncating the
  tooltip at the first embedded quote (visible live: "Sleeping Mode:
  disconnect STT entirely. Say" and nothing after). Fixed by switching to
  Pi's exact hint wording, which avoids quoting "Hey Jarvis" at all. Also
  added a persistent dashboard banner while actually Sleeping, matching
  Pi's `_idle_disconnected` banner — Mac had no equivalent at all before
  this.

## [3.25.6] — 2026-10-02

### Added

- **ElevenLabs voice and model step in `RTT-Config.sh`** (and the
  installer), via a new `run_elevenlabs_setup` in
  `RealTimeTalk-config-lib.sh`. It lists the account's own voices
  (cloned/professional/generated, plus Lily) and every TTS-capable model
  live from the ElevenLabs API, marks the current choice, and writes
  `elevenlabsVoiceId` / `elevenlabsModel` to `rtt_tts_config.json`. Enter
  keeps the current values; a voice ID can also be pasted directly, which
  is the fallback when the key lacks `voices_read`. Skipped when there's no
  ElevenLabs key or `elevenlabs` isn't in the TTS order. Ported from the Pi
  fork's v3.25.6, adapted for Bash 3.2: the Python helper is written to a
  `mktemp` file and run by path, rather than the Pi's `python -c
  "$(cat <<'PYEOF' ...)"`, because Bash 3.2 mis-parses quotes inside a
  heredoc nested in `$( )`. Running it by path also keeps stdin on the
  terminal so `input()` works.

## [3.25.5] — 2026-10-02

### Added

- **`elevenlabsModel` in `rtt_tts_config.json`** selects the ElevenLabs
  model (default `eleven_v3`, unchanged). The model was hardcoded, which
  made an instant voice clone sound very different from the ElevenLabs
  website: `eleven_v3` drifts a quick clone toward a generic voice. Stored
  in a list cell (`_elevenlabs_model[0]`) like this fork's
  `_elevenlabs_voice_id`, and the startup log line now prints the model next
  to the voice id. Ported from the Pi fork's v3.25.5.

### Not ported

- **Pi fork's v3.25.4** (daemon-owned PipeWire echo-cancel module) is
  PipeWire-only and doesn't apply to macOS.
- **Pi fork's v3.25.7** fixed `main()` binding `_elevenlabs_voice_id` /
  `_elevenlabs_model` as function locals (no `global`), so the configured
  voice was never used there. This fork mutates list cells
  (`_elevenlabs_voice_id[0] = ...`), which reaches the module-level object
  from any scope, so it never had that bug.

## [3.25.3] — 2026-10-02

### Fixed

- **DTMF commands didn't take effect on the Gemini STT engine until the
  next transcript.** The force flags (active / silent / monitor /
  deep-sleep) were only applied in `BaseVoiceSession._send_mic`, which the
  OpenAI engine uses but `GeminiTranscribeSession` doesn't (it has its own
  `_gemini_sender`). On Gemini, active/silent waited for the next transcript
  in `_handle_transcript`, and monitor and deep-sleep were never applied.
  The flag handling now lives in a shared `_apply_dtmf_flags(ws)` that both
  send loops call each iteration. Ported from the Pi fork's v3.25.3, keeping
  this fork's `_last_interaction` and `_sleep_requested` / `_is_sleeping`
  deep-sleep state rather than the Pi's `_last_activity` /
  `_idle_disconnected`.

## [3.25.2] — 2026-09-24

### Fixed

- **`RealTimeTalk-config-lib.sh` now accepts Gemini API keys starting with
  `AQ.`** — the newer key format, usually 53 characters. It previously only
  accepted the legacy `AIza...` format (39 characters, still accepted), so
  a real `AQ.` key hit the "doesn't look like a gemini key" warning and was
  refused unless overridden. An `AQ.` key that isn't 53 characters now gets
  a "truncated paste?" confirm rather than a hard rejection. Ported from
  the Pi fork's v3.25.2, adapted: `ensure_provider_key()` here takes the
  prefix regex as an explicit parameter rather than switching on `$prov`
  internally, so the port added an optional `<hint>` parameter for the
  human-readable "expected X..." wording (an alternation regex like
  `^(AQ\.|AIza)` isn't readable as-is once its leading `^` is stripped).
  README.md/DEPLOYMENT.md updated to match.

### Not ported

- **Pi fork's v3.25.2 fix for SIGTERM being ignored while auto-sleeping**
  does not apply here. That bug was Pi's `main()` blocking in
  `run_in_executor(None, _wake_event[0].wait)` while asleep, which never
  looked at `stop_event` until woken. This fork's equivalent sleep-wait
  already races `wake_task`/`stop_task` via
  `asyncio.wait([...], return_when=asyncio.FIRST_COMPLETED)` — an
  `asyncio`-native wait that the signal handler's `stop_event.set()`
  interrupts immediately — so it was never exposed to this bug.

## [3.25.1] — 2026-09-24

### Added

- **ElevenLabs TTS voice is now configurable**, not hardcoded to "Lily."
  `_resolve_elevenlabs_voice_id()` reads an `elevenlabsVoiceId` key from
  `rtt_tts_config.json` at startup (falling back to the previous
  `DEFAULT_ELEVENLABS_VOICE_ID` — Lily — if absent/blank), stored in the
  same mutable-list-cell pattern as the existing TTS/STT key globals so
  `_elevenlabs_tts_to_mp3()` can read it without a module-level rebind.
  **No interactive setup prompt writes this key yet** — for now it only
  takes effect if `elevenlabsVoiceId` is added to `rtt_tts_config.json` by
  hand; `run_tts_setup` doesn't ask for it.

### Fixed

- **`RealTimeTalk-config-lib.sh`'s TTS-order setup step no longer clobbers
  the rest of `rtt_tts_config.json`.** It previously did
  `json.dump({"order": terms}, ...)`, overwriting the whole file — any
  other key (like the new `elevenlabsVoiceId` above) set by hand or by a
  future setup step would be silently destroyed the next time someone ran
  `RTT-Config.sh`'s TTS-order step. Now reads the existing config first
  and merges `terms` into it before writing back.

## [3.25.0] — 2026-09-24

### Added

- **`RealTimeTalk-install-mac.sh` now builds and wires in the mic-permission
  wrapper app automatically** (new §5.6), instead of leaving it as a
  manual post-install step users had to remember from README/DEPLOYMENT.
  Detects "already set up" by whether `~/Applications/RealTimeTalk.app`'s
  binary already exists — not plist presence — so re-running the installer
  later (e.g. to change audio devices) finds the existing wrapper and keeps
  it wired in rather than silently reverting a working mic-permission setup
  back to a bare `python3` LaunchAgent. Prompts once to build it
  (`RealTimeTalk-build-wrapper-mac.sh`, needs Xcode CLT) if missing, falls
  back gracefully to bare `python3` with a retry hint if the build fails,
  and renders the plist's `ProgramArguments` to launch the wrapper binary
  directly when in use (collapsing the venv-python + daemon-path entries
  into one, matching the wrapper's own arg-forwarding behavior — extra
  flags like `--mic-gate`/`--input-device` still pass straight through).
  README.md and DEPLOYMENT.md's mic-permission sections now point to this
  automatic path first, keeping the manual plist-edit steps as a fallback
  for anyone who skips the prompt or moves `SKILL_DIR` after building.

## [3.24.0] — 2026-09-18

### Added

- **RTT-Config button on the Calibration page**, next to Monitor — makes
  the re-runnable configure script discoverable from the dashboard, not
  just the docs. It can't drive the script's interactive prompts directly
  (no way for a browser click to answer hidden-key/menu prompts), so it
  opens a small panel with the exact `bash <absolute-path>/RTT-Config.sh`
  command and a Copy button — same command on every install regardless of
  where the skill lives, via the new `RTT_CONFIG_SCRIPT` module constant
  (`os.path.dirname(os.path.abspath(__file__))`-based, same pattern the
  DTMF launcher already used). Zero new server-side surface — pure
  client-side JS toggling a hidden `<div>`, no new HTTP endpoint, no
  ability for the dashboard to spawn a shell it didn't already have.

### Changed

- **`RealTimeTalk-configure.sh` renamed to `RTT-Config.sh`** (shorter, and
  matches the dashboard button's label). All references updated
  (`RealTimeTalk-config-lib.sh`, `RealTimeTalk-install-mac.sh`,
  `RealTimeTalk-daemon.py` comments, `README.md`, `SKILL.md`, `CLAUDE.md`);
  `RealTimeTalk-config-lib.sh` itself keeps its name (sourced internally,
  not meant to be typed directly). Old CHANGELOG entries below still say
  `RealTimeTalk-configure.sh` — left as historical record, not rewritten.

## [3.23.1] — 2026-09-18

### Fixed

- **Fuzzy voice-command matching false-fired on ordinary questions,
  hijacking the turn.** Reported live: asking "what's on your keyword
  list?" triggered "monitoring ON" instead of being answered.
  `_matches_phrase`'s fuzzy pass only requires 60% of a *phrase*'s words to
  appear in the transcript — for short phrases where one word is the agent
  name (in nearly every utterance) and another is a common word ("on",
  "off", "start", "stop", "please", "to"), any unrelated sentence
  containing both cleared the bar without the actual command word
  ("monitor"/"monitoring"/"sleep"/etc.) ever being said. Confirmed on a
  wider audit than the original report: also false-fired
  `MONITOR_ON`/`MONITOR_OFF` on "turn on/off the porch light", "start a
  timer", "please stop what you're doing", "begin the meeting", "the game
  end[ed]"; `SLEEP_PHRASES` (worst case — silences the daemon with no
  confirmation and no fallback) on "go to the store website...", "go to
  sleep mode settings..."; and `OWNER_ONLY_ON_PHRASES` on "get that book
  to me...".
  Added `_matches_phrase_exact()` (substring-only, no fuzzy pass) and
  switched every phrase set that fires immediately with no confirmation
  step — `SLEEP_PHRASES`, `MONITOR_ON/OFF_PHRASES`,
  `OWNER_ONLY_ON/OFF_PHRASES`, `CONTINUE_PHRASES` — to use it.
  `WAKE_PHRASES` keeps the fuzzy `_matches_phrase` (verified still working:
  "zeebot break up" still fuzzy-matches "zeebot wake up") since a false
  wake is cheap — it only asks "Yes?" and self-corrects on no reply.
- Also fixed while auditing: the separate `_monitor_on`/`_monitor_off`
  ASCII-normalization heuristic's `_stop_words` was missing "stopping"
  (and "ending", added for symmetry with "starting" already being in
  `_start_words`) — "stopping monitoring" would have incorrectly turned
  monitoring **on** instead of off.

## [3.23.0] — 2026-09-18

### Added

- **STT is now optional — RealTimeTalk can run TTS-only.** With no
  OpenAI/Gemini key configured (or `rtt_stt_config.json`'s `"provider"`
  explicitly set to `"none"`), `_resolve_stt_engine()` resolves to the new
  `STT_ENGINE_NONE` and `main()` skips mic/wake-word session setup
  entirely — no `sys.exit(1)` anymore. The HTTP server, dashboard, and
  `POST /speak` keep working unchanged, so OpenClaw can still push text to
  be read aloud. Dashboard shows "Text-only (no STT)" instead of a raw
  `none`.
- **TTS engine order is now configurable and droppable**
  (`~/.openclaw/workspace/rtt_tts_config.json`'s `"order"`, resolved once
  at startup by the new `_resolve_tts_order()` into the module-level
  `TTS_ORDER`). Default order is unchanged (ElevenLabs → Edge TTS → OpenAI
  TTS → `say`); any engine can be dropped except `say`, which is always
  force-appended as the last-resort entry since it needs no key or
  network. `_synthesize()`'s hardcoded engine chain is now a loop over
  `TTS_ORDER` dispatching to small per-engine handler functions — same
  audio output, same logging, for anyone who never touches the new config.
- **`RealTimeTalk-configure.sh`** (new): re-runnable setup for STT
  keys/engine (including the new Skip → TTS-only option), an ElevenLabs
  key prompt, the TTS engine order, and the STT vocabulary hint list —
  safe to run anytime without repeating brew/venv/device/plist setup.
  Checks the shell environment (`OPENAI_API_KEY`, `GEMINI_API_KEY` /
  `GOOGLE_API_KEY`, `ELEVENLABS_API_KEY`) and offers a key found there
  before prompting.
- **`RealTimeTalk-config-lib.sh`** (new): the shared
  `run_stt_setup`/`run_tts_setup`/`run_vocabulary_setup`/
  `ensure_provider_key`/`write_stt_engine` functions behind both the new
  configure script and `RealTimeTalk-install-mac.sh`'s §4, so the two
  entry points can't drift out of sync.

### Changed

- `RealTimeTalk-install-mac.sh`'s STT-key interview (previously inline)
  now delegates to `RealTimeTalk-config-lib.sh`, and no longer hard-fails
  the install when no STT key ends up configured — it offers to continue
  in TTS-only mode instead.

Not yet ported to the Pi fork (`github.com/w2ayz/openclaw-RealTimeTalk`) —
both the STT-bypass and configurable-TTS-order concepts apply there too,
adapted to its idioms (`piper` in place of `say`).

## [3.22.19] — 2026-09-18

### Fixed

- **v3.22.18's uncalibrated-gate warning could false-positive on a
  genuinely calibrated setup.** It compared `MIC_GATE_PEAK <= 80`, but
  this machine's own LaunchAgent already passes an explicitly
  calibrated `--mic-gate 64` — a real, working value below the
  threshold, which would have logged a spurious "looks uncalibrated"
  warning on the very next restart. Caught before restarting to pick
  up v3.22.18. Now checks whether `--mic-gate` was ever passed on the
  command line at all (`sys.argv`), not the resulting number — a low
  value from real calibration is not a problem; only the untouched
  compiled-in default is. Ported the same fix to the Pi fork's two
  raw-signal-path warnings.

## [3.22.18] — 2026-09-18

### Fixed

- **Default `MIC_GATE_PEAK` raised 20 → 80.** That value (set in the very
  first Mac-native commit, `7737a1c`, tuned for UI/interrupt sensitivity
  under OpenAI's then-current *server-side* VAD) sat almost exactly at
  `MIC_GATE_MIN`'s "quietest usable room" floor. Since the move to
  `gpt-live-transcribe` (`turn_detection: null` — no server-side VAD;
  `OpenAIRealtimeSession` runs its own client-side speech start/stop
  keyed off this same gate), that low a value meant ordinary room/fan
  noise sat above the gate almost everywhere, so
  `CLIENT_VAD_STOP_SILENCE_SECS` of continuous "silence" was never
  reached, `input_audio_buffer.commit` never fired, and OpenAI
  transcripts never finalized — i.e. voice transcription not working
  out of the box on a fresh deploy. 80 is a safer *uncalibrated* floor,
  not a substitute for real per-room calibration.

### Added

- **Startup warning** when an OpenAI key is configured and
  `MIC_GATE_PEAK` is still at/below that uncalibrated floor (80),
  pointing at `--calibrate`.
- **Installer now offers to calibrate the mic** (`RealTimeTalk-install-
  mac.sh`, new step in "── 5. Audio devices ──") — runs `--calibrate`
  for the selected input device, parses the recommended value, and
  wires it in as `--mic-gate` in the LaunchAgent args. Explains why this
  matters now (OpenAI's removed server-side VAD) before asking.
- Ported the awareness (not the numeric default — Pi's `MIC_GATE_PEAK
  = 300` and `AGC_MIC_GATE = 60` already reflect deliberate reasoning
  for this exact concern, and the AGC path is a self-normalizing
  mechanism a Mac-style numeric bump doesn't apply to) to the Pi fork:
  a matching startup warning on its two raw-signal paths (explicit
  `--input-source`, and the static fallback when AGC is unavailable —
  deliberately *not* the AGC-active path), plus a post-install note in
  `RealTimeTalk-install-pi.sh` when an OpenAI key is configured.

## [3.22.17] — 2026-09-18

### Added

- **`rtt_stt_config.json` now self-seeds a starter `"vocabulary"` on
  startup** via new `_ensure_stt_config_seeded()`, called from `main()`
  right before the vocabulary is read for the STT engines. Fixes an
  upgrade gap: a daemon updated in place (`git pull` + restart, no
  installer re-run) from a pre-v3.22.4 version — which never had this
  file at all — silently started with an empty custom-vocabulary hint
  for both STT engines. Seeds `[agent_name, "OpenClaw", "STT", "TTS",
  "RealTimeTalk", "RTT"]` when the file is missing, or when it exists
  but has no `"vocabulary"` key yet (e.g. one written by the installer's
  `write_stt_engine`, which only ever wrote `provider`/`fallback`).
  Never touches `provider`/`fallback`, and never overwrites a
  `"vocabulary"` key that already exists — including a deliberately
  emptied `[]`, which is left as-is rather than reseeded. Verified
  against 4 scenarios: missing file, provider-only file, an already-
  customized vocabulary, and a deliberately emptied one.

### Fixed

- **Installer's `write_stt_engine` no longer wipes the config file.**
  It previously overwrote `rtt_stt_config.json` outright with just
  `{"provider":..., "fallback":...}` whenever the STT-provider step ran
  (options 1-3) — destroying any `"vocabulary"` list the daemon had
  seeded or the user had customized. It now merges `provider`/`fallback`
  into the existing file instead. Verified: rerunning the installer
  with a different provider choice now preserves an existing
  `"vocabulary"` list untouched.

## [3.22.16] — 2026-09-17

### Changed

- **`_split_sentences` now also breaks on line breaks, ':', and ';'** —
  previously it only split on `.!?`/`。！？`, so a `/speak`-pushed bullet
  list (newline-separated, no periods between items) was queued to
  ElevenLabs as a single oversized chunk. Confirmed live: a 4-item news
  bullet list rendered as one ~19s ElevenLabs call producing 59.7s of
  audio, versus 8-10s for normal single-sentence chunks. New
  `_CHUNK_BOUND_RE` (used only by `_split_sentences`, not by
  `_last_sentence_boundary`/`_release_point` — those still decide when
  live-streamed text is safe to release, a separate question from how a
  released region gets sliced for TTS) adds `\n+`, and `:`/`;`/`：`/`；`
  reusing `_is_fake_boundary`'s digit-adjacency guard so clock times
  ("4:20") and ratios ("3:1") aren't split mid-number — verified against
  the actual news text (splits per bullet, colon-led intro/closing
  clauses split correctly) and against time/ratio/numbered-list/URL edge
  cases.

## [3.22.15] — 2026-09-17

### Changed

- **`ELEVENLABS_TIMEOUT` raised 15s → 30s.** Observed live: a news-brief
  chunk mixing English proper nouns into Chinese text took ElevenLabs
  >15s to render and hit the timeout, dropping that one chunk to the
  Edge TTS fallback — which, unlike ElevenLabs' single-voice multilingual
  `eleven_v3` rendering, must split mixed-script text into separate
  zh/en segments and alternate voices per segment. That produced an
  audible voice switch mid-reply. Successful ElevenLabs calls the same
  session were already taking up to ~13s, so 15s was cutting it close
  for longer chunks; 30s gives headroom before falling through to a
  fallback engine that can't preserve one voice across languages.

## [3.22.14] — 2026-09-17

### Changed

- **Docs: generic "the agent" instead of the hardcoded default name in
  explanatory prose** (README, DEPLOYMENT.md) — this daemon's agent name
  is configurable (`--agent-name`, default `Zeebot`), so prose like
  "Zeebot's reply text" or "Zeebot only acts on the enrolled owner's
  voice" read as if the name were fixed. Left every *literal* citation of
  the actual default value untouched (installer prompts, config examples,
  the `"vocabulary"` JSON example) — those are accurate as written; only
  generic conceptual references changed. Also fixed a stale diagram in
  the "How it works" section still showing `gpt-4o-transcribe (server-side
  VAD)` as the only STT path — updated to reflect both engines and
  v3.22.13's client-side VAD on the OpenAI path. Docs-only, no code change.

## [3.22.13] — 2026-09-17

### Added

- **Shared custom-vocabulary list now hints both STT engines.**
  `rtt_stt_config.json`'s `"vocabulary"` array already fed Gemini's
  `custom_vocabulary`; it now also feeds OpenAI's `keywords` via a new
  `OPENAI_TRANSCRIPTION_KEYWORDS`, built from the same source in `main()`.
  Terms containing `<`, `>`, CR, or LF are filtered out for OpenAI only
  (its API rejects the *whole* session update on one bad term; Gemini has
  no such constraint), with a warning naming any dropped term.

### Changed

- **OpenAI engine switched from `gpt-4o-transcribe` to `gpt-live-transcribe`.**
  Verified live against the real API before making this change:
  `gpt-4o-transcribe` hard-rejects the `keywords` field outright — there is
  no way to get vocabulary hinting on OpenAI's side without this model.
  `gpt-live-transcribe` in turn hard-rejects *all* automatic turn detection
  (`server_vad`, what this daemon used before, and `semantic_vad` are both
  rejected — confirmed live) — only `turn_detection: null` is accepted.
  `OpenAIRealtimeSession` now drives its own client-side speech start/stop
  from mic chunk peak level in `_send_audio_chunk` (debounced: ~150ms
  sustained sound to start, ~700ms sustained silence to stop — chosen to
  match the old `server_vad` config's felt latency) and sends
  `input_audio_buffer.commit` itself on detected stop, reusing the
  existing calibrated `_mic_gate_ref` rather than a new threshold. Verified
  live before shipping: commit alone produces a transcript (no
  `response.create` needed), and multiple commits work correctly within
  one connection (no buffer-clear needed between turns). The now-dead
  `input_audio_buffer.speech_started`/`speech_stopped` event branches
  (gpt-live-transcribe never emits them under `turn_detection: null`) are
  removed from `_handle_engine_message`.
- Ported the existing `prompt` field support to the Pi fork's OpenAI
  session, which previously sent none at all — both forks now send
  matching `prompt` + `keywords`.

### Notes

- Keywords are a *hint*, not a guarantee, on both engines — verified live:
  the shared list fixed "Annabel" → "Annabelle" but did not fully correct
  a synthetic call sign in the same test. Documented in CLAUDE.md and
  README so this isn't oversold.
- Found while porting to Pi (fixed there, same commit): `GEMINI_CUSTOM_VOCABULARY`
  was declared but never populated in `main()` on that fork — Gemini custom
  vocabulary has been silently inert on Pi since it was introduced.

## [3.22.12] — 2026-09-17

### Notes — branch reconciliation

`feat/gemini-stt-engine` (this session's working branch, PR #3) had
already been merged into `main` at v3.22.3 — unnoticed all session, since
nothing here ever checked. After that merge, `main` moved forward
independently with its own v3.22.4 (language-gate log level) and v3.22.5
(wake-log engine naming) — **both functionally identical to fixes this
session separately ported from the Pi fork under the same intent**, one
of them even colliding on the exact version number "3.22.4" with
completely different content on each side. `main` also carried two older
fixes (`bcb0287` keychain `SecretRef` resolution, `8f8b372` ffmpeg
runtime path lookup) this branch never had, because the branch forked
before they were merged.

This entry is the result of merging `origin/main` into this branch,
resolving the conflicts, and renumbering everything after the
already-shipped `main` v3.22.4/v3.22.5 so no version number is reused for
different content. The former "v3.22.11" entry (wake-log + language-gate
log level, "ported from the Pi fork") is removed from this file — it
described the same fixes `main` had already shipped one day earlier under
v3.22.4/v3.22.5; see those entries below for the real history. Going
forward, work happens on `main` directly.

## [3.22.9] — 2026-09-17

### Notes — Pi fork version-lock check

Checked all six Pi-fork commits between `2d6a7e6` and `60c6390` for Mac
applicability (see [[rtt-forks]]):

- **Already covered**: the Pi's v3.22.7 (wake-log engine naming) and
  v3.22.9 (language-gate log level) fixes are the same ones `main`
  independently shipped as v3.22.5 and v3.22.4 above — no further action.
- **Already present, no port needed**: the Pi's v3.22.8 EN/ZH
  punctuation-gate fix was itself a port *from* this fork (its own commit
  message says so, byte-identical); the Pi's v3.22.10 ElevenLabs
  Lily/`eleven_v3` switch brought Pi in line with a voice this fork
  already used.
- **Pi-only, not applicable**: v3.22.6's `load_gemini_key` fix — this
  fork never had that bug (it's always had `load_gemini_key()` defined).
- **Already handled**: the `.claude/` gitignore policy below (v3.22.8)
  independently matches the Pi's `60c6390`.

## [3.22.8] — 2026-09-17

### Added

- **Pre-commit quality gate + repo-local `CLAUDE.md`.** A cross-model audit
  of this repo's commit history found two real bugs that shipped and only
  surfaced at runtime: v3.22.0's `_cli_stt_engine` referenced but never
  declared on the Pi fork (`NameError`, startup crash-loop), and v3.21.0's
  bare `time.monotonic()`/`time.sleep()` with no top-level `import time`
  (`NameError`, every streamed reply crashed). Both are syntactically
  valid Python — `py_compile`/`bash -n` can't catch either — and neither
  was caught before commit under any of the models that have worked on
  this repo.
  - `.githooks/pre-commit` runs `ruff check --select F821,E9` (undefined
    names, syntax errors) on staged Python files and blocks the commit on
    a hit — verified against the actual historical bug content: it flags
    both incidents above. Activate once per clone with
    `git config core.hooksPath .githooks` (this file is tracked, unlike
    `.git/hooks/`, so it survives every clone).
  - `.claude/` is fully gitignored — this repo is public, and `.claude/`
    can hold session artifacts (transcripts, `EnterWorktree` worktrees,
    scratch scripts) that must never be committed. A `.claude/settings.json`
    `PreToolUse` convenience hook is fine to keep locally/untracked, but
    never staged. `git config core.hooksPath .githooks` is therefore a
    manual, one-time step per clone — CLAUDE.md says so plainly.
  - `CLAUDE.md` documents the two-fork version-lock convention, the bash
    3.2 gotchas in the install scripts, why the hook exists, and how to
    verify runtime behavior in the absence of a real test suite.

## [3.22.7] — 2026-09-16

### Changed

- **Installer + Deployment.md now support Gemini-only, OpenAI-only, or both
  STT providers.** The installer's step 4 is an interactive choice menu —
  `[1] OpenAI Realtime / [2] Gemini Transcribe Live / [3] Both / [4] keep
  existing` — instead of a hard OpenAI requirement:
  - Each key is prompted with hidden input, checked against the expected
    format (`sk-...` / `AIza...`, override confirm on mismatch) and
    **verified against the provider API** (best-effort — offline installs
    continue with a warning; `401`/`403` keys are refused and not saved).
  - With both keys you pick the default engine; the other provider is written
    as the fallback. With one key the engine is chosen automatically. Choice
    `[4]` leaves everything untouched.
  - Existing keys prompt "Enter to keep, or paste a replacement", so re-running
    the installer never forces a re-entry.
  - The engine choice goes to `~/.openclaw/workspace/rtt_stt_config.json`
    (v3.22.6's daemon-owned file); the installer never writes `talk.stt` to
    `openclaw.json`. Exits with dual-provider instructions if neither key ends
    up configured.
- Deployment.md: §1 prerequisite now lists "OpenAI **and/or** Gemini";
  §2 runtime-state table gained the `rtt_stt_config.json` row; §3 restructured
  into 3.1 (provider keys — either or both) and 3.2 (engine selection +
  resolution order + fallback semantics: boot-time, not live failover);
  §4 installer step list matches the new prompt flow.

## [3.22.6] — 2026-09-15

### Changed

- **STT engine settings moved out of `openclaw.json` into the daemon's own
  config file: `~/.openclaw/workspace/rtt_stt_config.json`**
  (`{"provider": "...", "fallback": "...", "vocabulary": [...]}` — same shape
  the old `talk.stt` block used). OpenClaw's TalkSchema has no `stt` key, so
  keeping the block in `openclaw.json` caused a recurring mess: the gateway
  **stripped it on every config rewrite** (silent revert to OpenAI STT on next
  daemon restart), **blocked config hot-reloads** while it was present
  ("config reload skipped (invalid config)"), and `openclaw models status` /
  `config validate` **hard-failed** with "Unrecognized key: stt".
- Resolution priority is unchanged: CLI `--stt-engine` > daemon config file >
  legacy `openclaw.json` `talk.stt` (still read for unmigrated configs) >
  key-availability auto > openai. The custom-vocabulary loader uses the same
  source chain. (Pi fork ports the same change, its own v3.22.4.)

## [3.22.5] — 2026-09-16

### Fixed

- **Wake log line named the actual STT engine.** It hardcoded
  "reconnecting to OpenAI" (predates the Gemini engine), so a Gemini session
  waking from auto-sleep logged a false `reconnecting to OpenAI`. The line is
  no longer emitted from the sleep block — naming a provider there would have
  to guess — and is instead emitted after `_resolve_stt_engine()` has run, so
  it reports the engine actually about to be connected. A new loop-local
  `_woke_from_sleep` carries the "we just woke" fact across to that point.
  The Mac-only `_log_entry("system", "Reconnecting…")` portal event is
  unchanged.

### Notes

- Log-text change only; no behaviour difference. Ports the Pi fork's v3.22.7
  fix, adapted to this fork's sleep loop (`_sleep_requested` / `_is_sleeping`
  rather than the Pi's `_idle_disconnected`), and keeps this fork's wording
  ("Wake received —" vs the Pi's "Wake signal received —").

## [3.22.4] — 2026-09-16

### Changed

- **Language-gate rejections now log at `info`, not `debug`.** A transcript
  dropped by the EN/ZH gate or the whitelist gate was invisible in the journal
  at default log level, so the symptom was an utterance that passed the owner
  check and then simply drew no reply — indistinguishable from the agent
  ignoring you. Both drop paths now report at `info`; the message text is
  unchanged, and there is no behavioural change. This is exactly the failure
  mode that hid the Pi fork's Chinese-punctuation bug for so long (Pi v3.22.8):
  the gate was discarding every Chinese sentence containing `？` `。` `，` `！`,
  and nothing was logged to say so.

### Notes

- Log-level change only; no behaviour difference. Ported to the Pi as v3.22.9.

## [3.22.3] — 2026-09-15

### Fixed

- **Auto-sleep log line named the actual STT engine.** It hardcoded
  "disconnecting OpenAI" (predates the Gemini engine), so a Gemini session
  auto-sleeping logged a false "disconnecting OpenAI". Now reports the
  resolved engine (`_active_stt_engine`).

## [3.22.2] — 2026-09-15

### Fixed

- **Dashboard `#dp` STT label now shows the resolved engine.** It rendered
  `_cli_stt_engine or "openai"`, so a session started via config
  (`talk.stt.provider`, no CLI flag) displayed `STT: openai` while actually
  running Gemini. `main()` now records the engine it actually resolved into
  `_active_stt_engine` each session and the label prefers it. (Pi fork ports
  the same fix in v3.22.2.)

## [3.22.1] — 2026-09-15

### Fixed

- **Gemini engine auto-sleep reconnect loop (dashboard spam + zombie sessions).**
  `GeminiTranscribeSession._connect_and_run` has an internal reconnect loop for
  the 10-min proactive reset, but it never checked sleep state: when auto-sleep
  fired, `_idle_watcher` closed the socket and returned, and the loop immediately
  reconnected — re-firing the idle watcher ~every 30 s while asleep ("Auto-sleep
  after N min idle" spamming the dashboard, idle counter climbing forever).
  Worse, `/wake` could not recover it: `main()` stays blocked inside
  `session.run()`, so the wake event it waits on is never reached. The loop now
  returns to `main()` when `_sleep_requested` is set, holding at the /wake gate
  like the OpenAI engine. (Pi fork ports the equivalent `_idle_disconnected`
  check in v3.22.1.)

## [3.22.0] — 2026-09-15

### Added

- **Gemini 3.5 Transcribe Live as an alternative / fallback STT engine.**
  - New `BaseVoiceSession` abstraction, with engine-specific `OpenAIRealtimeSession`
    and `GeminiTranscribeSession` subclasses.
  - Mic capture, wake/sleep phrase handling, owner-only speaker verification, and
    Zeebot routing are shared across both engines.
  - Engine selection priority: CLI `--stt-engine` > `talk.stt.provider/fallback`
    in `~/.openclaw/openclaw.json` > whichever API key is available > default OpenAI.
  - Gemini uses the raw v1alpha WebSocket protocol: 16 kHz PCM16 mono,
    `realtime_input` audio chunks, `audio_stream_end` for graceful shutdown,
    `voiceActivity` ACTIVITY_START/ACTIVITY_END events for owner-only segment
    capture, and `inputTranscription` finals. Captures at the same 24 kHz rate
    as OpenAI, then downsamples 24 kHz → 16 kHz per chunk before sending.
  - Proactive reconnect every 9 minutes to stay ahead of Gemini's ~10-minute
    session cap.
  - Custom vocabulary is populated at startup from the agent name (`Zeebot`),
    `OpenClaw`, and any terms in `talk.stt.vocabulary` in `openclaw.json`.
  - Dashboard `#dp` device panel now also shows the active STT engine alongside
    the existing TTS engine indicator.
  - Supports Gemini-only users: if only a Gemini API key is configured, the
    daemon defaults to Gemini without requiring an OpenAI key.

### Changed

- `load_openai_key()` is now permissive: it logs a warning and returns `""` if
  no OpenAI key is configured, allowing the engine-resolution logic to fall
  back to Gemini. A missing key for the *selected* engine is still a fatal error.

### Pi Fork

- Ported the same `BaseVoiceSession` refactor to
  `https://github.com/w2ayz/openclaw-RealTimeTalk` (v3.22.0 lockstep), with
  Pi-specific adaptations for PipeWire/ALSA capture, Piper TTS, OpenWakeWord,
  and DTMF/HTTP controls.

## [3.21.8] — 2026-09-08

### Fixed

- **`_resolve_provider_api_key()` returned an unresolvable SecretRef as the API key itself.** A config rewritten to `{"source":"store","provider":"default","id":"OPENAI_API_KEY"}` (no such store provider exists) fell through the `source=="file"` branch and came back as a dict — which became the bearer token, so every OpenAI Realtime STT connect died with `3000 invalid_request_error.invalid_api_key` and the agent could not hear anything. The helper now also resolves `store` refs — trying the environment variable named by `id`, then the top level of every configured file-based secrets provider — and any unrecognized SecretRef shape resolves to `""` (raising a clear "no key" error) instead of being returned as the key. Fixes both the OpenAI and ElevenLabs loaders. The underlying key was verified valid; only the reference was broken. **Pi fork: same fix in its `load_openai_key()` (v3.21.8 lockstep).**

## [3.21.7] — 2026-09-08

### Changed

- **The dashboard `#dp` device panel's trailing slot now shows the live TTS engine instead of a redundant Owner-only/Everyone label.** The `👤 Owner Only` / `Everyone` nav button directly above the panel already signals that state (and highlights green when owner-only is active), so the panel's `👤 Owner-only` text was duplicating it. That slot now reads `🗣 TTS: <engine>` — whichever of the ElevenLabs → Edge → OpenAI → `say` chain actually produced the audio, brightened (teal, bold) while speaking and dimmed to the last-used engine when idle. `_synthesize()` records the winning engine in a new module global `_last_tts_engine`; `_dashboard_dynamic()` renders it, so it updates live over the existing 3 s `/dashboard-frag` poll. No layout change beyond the swapped slot. **Pi fork: parallel change needed to keep the v3.21.7 lockstep** — the Pi dashboard has the same `#dp` panel but its own `_synthesize`/TTS chain (Piper for English), so adapt rather than cherry-pick.

## [3.21.6] — 2026-09-07

### Fixed

- **A `/speak` readout queued while the agent's reply was still streaming was never read aloud — and every later player deadlocked.** The `/speak` handler sets `_speak_used_this_turn`, which makes `_consume_stream()` skip `speaker.final(reply)` at chat-final so the reply isn't double-spoken — but nothing ever told the turn's `StreamingSpeaker` it was finished. Its synth worker only breaks on an empty queue once `_final_given` is set, and its playback worker never receives the `"end"` item — so both spin forever, and the playback worker holds `_speak_lock` for the rest of the process's life. The queued `/speak` text waits on that lock forever (observed live on the Pi fork: a 3116-char news roundup queued at 21:42 was still silent 10+ minutes later, `_is_speaking` stuck true with the dashboard's "agent is speaking…" banner up). `StreamingSpeaker` gained `abandon()` — sets `_final_given` so the workers drain what's already queued (the text streamed before the `/speak` arrived still plays) and exit cleanly — and `_consume_stream()` calls it in the `_speak_used_this_turn` branch at chat-final. The timeout branch already had the equivalent via `reset()`. Ported from the Pi fork's v3.21.6 (shared core is byte-identical in both regions).
- **Versioned here for the record: the punctuation-only Edge TTS fragment skip from PR #1** (merged after `[3.21.5]` with no changelog entry) — `_edge_tts_to_pcm` now skips `_split_by_script` fragments with no CJK/alphanumeric character, so fragments like `":"` or `"、"` no longer become standalone Edge requests that can return rc=0 with no audio and trip the slow full-reply fallback.

## [3.21.5] — 2026-09-07

### Docs

- **The OpenClaw wiring instructions pointed at the retired `TOOLS.md`.** `README.md` and `DEPLOYMENT.md` §8 both told the operator to add the `/speak` capability note to `~/.openclaw/workspace/TOOLS.md`. OpenClaw 2026.8 retired that file — the runtime no longer reads it — and local tool notes now live in the `## Tools` section of `AGENTS.md` (`openclaw doctor --fix` migrates an existing `TOOLS.md` in place). Both docs now say `AGENTS.md` → `## Tools`, with a short note for workspaces that still carry a legacy `TOOLS.md`. The installers were never affected — they don't write the snippet, the operator pastes it.

## [3.21.4] — 2026-09-07

### Fixed

- **Every streamed gateway reply crashed with `name 'time' is not defined`.** The 3.21.0 streaming code (`StreamingSpeaker.feed()`, `_release_point()`, `_playback_worker`) calls bare `time.monotonic()` / `time.sleep()`, but this module never imported `time` at top level — the rest of the file uses function-local `import time as _alias`. So the first `assistant` stream delta from OpenClaw hit `speaker.feed()` → `time.monotonic()` → `NameError`, logged as `Error routing transcript: name 'time' is not defined`, and the whole turn aborted. Replies only got spoken when the agent separately called `/speak` (e.g. the news-reading skill), which routes through `_queue_speak`/`final()` and never touches `feed()`. Added `import time` at module scope. (The Pi fork already had it — Mac-only.)
  - Note this also means the spoken "Reading it to you now…" style acknowledgment never played, so the several seconds while the agent researches the answer were pure silence.

## [3.21.3] — 2026-09-07

### Fixed

- **The read-along highlight ran progressively slower than the speech and finished seconds behind.** `_play_audio`'s monitor loop derived the playback position as `tick_idx * TICK_SAMPLES` (50 ms of audio per loop iteration), but each iteration is `sleep(0.05)` **plus** a mic read, an `np.max` over an echo-window slice, and the `on_tick` callback — real time per tick runs a few ms over 50 ms, so a tick-counted position drifts ~10-15% behind over a long reply. Position is now wall-clock: anchored at `sd.play()` start with the output-buffer latency backed out, so the highlight tracks what's actually being heard. The same value now feeds the echo-window slice (barge-in monitor) and the Continue/Replay resume point, so `_play_audio` returns a **sample count** at interrupt rather than a tick index (`_save_pause`'s third argument changed meaning accordingly). The Pi fork already switched to wall-clock in its own 3.21.x work — this brings the Mac fork in line.

## [3.21.2] — 2026-09-07

### Fixed

- **`/continue` after an interrupted `/continue` hung silently — you couldn't resume a reading.** The 3.21.0 streaming refactor split `speak()` into `speak()` + `_synthesize()` + `_play_audio()` and **dropped the `_speak_lock.release()` from `speak()`'s `finally`**. The first `speak()` call (any `/continue`, `/replay`, wake confirmation, or one-off readout) acquired `_speak_lock` and never let go; the *next* `speak()` blocked forever on the acquire — no synthesis, no playback, no log line. Streamed replies (`StreamingSpeaker._playback_worker`) were unaffected because they release the lock correctly, which is why it only showed up on the second consecutive resume. `speak()` now releases the lock in its `finally` (guarded, so it can't double-release).
- **Barge-in during a streamed reply left the synthesis worker running.** A mid-reply interrupt stopped playback but never signalled `StreamingSpeaker`'s synth worker, so it kept calling `_synthesize()` on every remaining sentence — each a 10–15 s ElevenLabs request billing real quota — queuing audio nobody would play, for 20+ seconds after the reading stopped. The playback worker's interrupt path now sets `_gen_stop` and drains the queues; at most one already-in-flight sentence completes.
- **A long or quiet streamed reply could interrupt itself on its own echo.** `_play_audio`'s per-tick coupling EMA was allowed to drift *downward* unbounded, and the streaming pipeline hands each sentence's ending `coupling_now` to the next sentence as its skip-guard threshold basis — so the barge-in threshold ratcheted down sentence over sentence (observed: 1191 → 626 in two sentences) until the speaker's own output tripped it (`peak=708 threshold=626`). `coupling_now` is now floored at the guard's honest measurement: the EMA may still rise for genuinely louder passages but never falls below what the 1 s guard actually measured.
- **`/continue` and `/replay` with nothing paused now log the no-op** instead of silently redirecting to the dashboard.

## [3.21.1] — 2026-09-07

### Added

- **POST `/speak` — OpenClaw can now push long text to the speaker reliably.** The local-only `/speak` endpoint previously accepted text only via the URL query string (`?text=...`), which mangles `&`, `#`, `+` and other characters that appear in real news copy, and was undocumented for the agent. It now also accepts the text in the request body — form-encoded `text=...` or raw UTF-8 — so an OpenClaw agent can read out a gathered news roundup with `curl -s -X POST --data-urlencode "text=<copy>" http://127.0.0.1:19000/speak`. GET still works unchanged. The endpoint works even while RTT is in auto-sleep.
- **README.md / DEPLOYMENT.md readout sections updated to the POST syntax** — both still showed the old GET-only `?text=` + manual-URL-encode curl one-liner and a "keep it to a spoken-length summary" caveat; the embedded `TOOLS.md` snippet installers copy into the agent workspace now uses `--data-urlencode` and notes long text streams (reading starts within the first sentence or two).

### Changed

- **`/speak` now reads through `StreamingSpeaker`** (new `_queue_speak`, shared by GET and POST) instead of the monolithic `speak()` path, so a long pushed text starts being read after its first sentence is synthesised rather than after the whole text is processed. Kept in lockstep with the Pi fork's v3.21.1.

## [3.21.0] — 2026-09-06

### Added

- **Streaming TTS — the reply starts being spoken while OpenClaw is still writing it.** The daemon no longer waits for the complete reply (chat-final) before synthesizing: a new `StreamingSpeaker` consumes the gateway's incremental `assistant` stream events and starts voicing the reply as soon as a configurable start threshold is met, overlapping generation with speech. The pipeline reuses the existing synthesis and playback machinery, refactored into two shared halves — `_synthesize()` and `_play_audio()` — so `speak()` keeps its exact previous behavior for `/speak`, `/continue`, `/replay`, wake confirmations, and one-off readouts.
  - New `GatewayClient.ask_stream()` async generator: races the gateway's stream queue against the reply future and yields `("delta", data)` events, then `("final", text)` resolved with the exact same fallbacks as `ask()` (chat-final → assistant stream → status-token → chat.history → stale-reply rejection). Codex `message`-tool turns (no streaming) fall through to today's whole-reply path automatically.
  - `TTS_MAX_SENTENCE` (env `RTT_TTS_MAX_SENTENCE`, default 500 chars) caps how long a single long sentence can stall the pipeline — the buffer flushes at the last clause boundary.
  - `replace` stream events (model rewrites its answer) reset the speaker mid-turn and re-arm it for the new text.

### Changed

- **New `RTT_TTS_START` environment variable** controls when TTS first starts on a reply (parsed once at startup):
  - `sentence` (default) — wait for one complete sentence before starting speech.
  - `time:N` — start after N seconds of streamed text.
  - `chars:N` — start once N characters have accumulated.
  - `words:N` — start once N words have accumulated.
  After the first release, the pipeline flushes on sentence boundaries as they complete, so a long reply keeps flowing.
- **Live "now reading" cue on the dashboard.** A `#nowreading` panel (outside the 3s-polled `#log`) streams the current speaking position from a new `/speech` SSE endpoint: the sentence being read with the in-progress word highlighted, plus a progress bar (`pos/tot`) that trails the live reply text by however long synthesis+playback takes. Shown for streamed replies and manual readouts (`/speak`, `/continue`, `/replay`) alike.
- **Voice barge-in still works across streamed sentences.** The playback worker measures the mic↔speaker coupling on the first sentence's guard and passes it to subsequent parts (`skip_guard`), so barge-in is never deaf for a full guard at the start of each sentence, and an `on_tick` callback reports read-along position.
- **`speak()` refactored** into `_synthesize()` (markdown strip → per-script split → TTS chain → concatenation → volume) + `_play_audio()` (sounddevice playback, PTT routing/keying, coupling monitor, Continue/Replay bookkeeping, auto-reduce) with no behavior change; the streaming pipeline reuses both. `_synthesize` gained `pad_lead`/`pad_tail` so streamed sentences don't get a silence gap between them — only the first sentence is lead-padded and the last tail-padded. Radio mode keys PTT once for the whole streamed turn.

## [3.20.1] — 2026-09-05

### Fixed
- **`_ptt_open()` flooded the log with an identical warning every 3 seconds when no radio was attached.** `_radio_hotplug_watcher` polls on a 3s loop and calls `_ptt_open()` whenever no PTT port is live; each call unconditionally logged `Radio PTT unavailable (no known radio interface found) — PTT disabled` (or the pyserial-missing / port-open-failed variants). On a Mac with no AIOC that's ~1,200 lines/hour of pure noise. `_ptt_open()` now logs the unavailable reason at `warning` **once per absent streak** (new `_ptt_unavail_logged` flag, cleared on a successful port open) and at `debug` — suppressed by the daemon's `INFO` level — thereafter. A radio plug-in still logs its `PTT ready` line, and a later unplug logs exactly one fresh warning.

## [3.20.0] — 2026-09-02

### Changed
- **Auto-sleep (10 min idle) is now text-only.** `_idle_watcher` no longer speaks "Going to sleep. Press Wake to reconnect." — it just writes the `Auto-sleep after N min idle. Press Wake to reconnect.` line to the dashboard log and flips the state pill to **SLEEPING**. The spoken line fired during quiet time (often an empty room) and was more startling than useful. The explicit "sleep phrase" voice command is unchanged and still speaks its confirmation.
- **TTS engine chain is now ElevenLabs → Edge TTS → OpenAI TTS → macOS `say`.** Edge TTS moves from unused-legacy to the first fallback after ElevenLabs: it's free, needs no API key, and speaks Chinese with native `zh-CN-XiaoxiaoNeural` / English with `en-US-AriaNeural` — for a bilingual (EN + ZH) user that beats OpenAI's English-accented Mandarin. `speak()` calls the new `_edge_tts_to_pcm()`, which splits the reply by script (`_split_by_script`) so each run uses its native voice, and abandons the whole engine (falls through to OpenAI TTS) if any segment fails rather than playing a half-rendered reply. OpenAI TTS is now strictly the paid network fallback.

### Fixed
- **Edge TTS skill path was a fragile hardcode.** Both the daemon (`EDGE_TTS_SCRIPT`) and the installer hardcoded `~/.openclaw/workspace/skills/edge-tts/scripts/tts-converter.js` as two independent absolute strings, each keyed off `$HOME` — a relocated OpenClaw workspace broke them, and the installer's `-f` check only proved the `.js` existed, not that `npm install` had run. Now:
  - The daemon resolves the path at import via `_resolve_edge_tts_script()`: `$RTT_EDGE_TTS_SCRIPT` → sibling `skills/edge-tts/scripts/tts-converter.js` (relative to the daemon file) → `$OPENCLAW_WORKSPACE/skills/edge-tts/...` → the official `~/.openclaw/workspace/skills/edge-tts/...`. First hit wins; missing Edge just drops the chain to OpenAI TTS.
  - `RealTimeTalk-install-mac.sh` step 2 resolves the same way, runs `npm install --omit=dev` in the skill's `scripts/` if `node_modules` is absent, verifies the script runs, and — key change — **treats a missing skill as a warning, not a fatal `exit 1`** (it's a fallback engine, not a hard dependency).
  - The installer writes the resolved path into the LaunchAgent plist as `RTT_EDGE_TTS_SCRIPT` (new `EnvironmentVariables` entry + `__EDGE_TTS_SCRIPT__` template placeholder), so the installer and the running daemon always agree on the location.
- **DEPLOYMENT.md §3.5 documented a hand-rolled Edge TTS install** (hand-write `package.json`, `npm install --prefix` at the skill root, hand-copy `tts-converter.js` "from your c2e-slack repo") that put `node_modules` in the wrong directory and depended on an unrelated repo. Replaced with `clawhub install edge-tts` / a repo clone to the official path, matching the skill's own `skill-info.json` (`install: { path: "scripts" }`).

## [3.19.0] — 2026-08-30

### Added
- **`RealTimeTalk-toggle.sh disable` / `enable`** — a persistent mic kill-switch. `disable` runs `launchctl bootout` + `launchctl disable` (so it stays off across reboots, not just until next login like `stop`), reaps the daemon directly if an older wrapper orphaned it, then verifies no RTT process is running and port 19000 is free before reporting success. `enable` runs `launchctl enable` (required before `bootstrap` — launchd silently refuses a disabled job) + `bootstrap` + `kickstart`, then polls `/status` until the daemon answers. `status` now also reports when the LaunchAgent is disabled. README's "Disabling RealTimeTalk" section leads with these; the raw `launchctl` sequence is kept as a collapsed reference.

### Fixed
- **DEPLOYMENT.md still said `toggle.sh restart` uses `kickstart -k` and "does NOT reload a changed plist".** Stale since 3.18.1 — `restart` switched to `bootout` + `bootstrap` and does reload the plist. Updated there and in the troubleshooting table.

## [3.18.1] — 2026-08-30

Mac-only packaging/lifecycle changes — no daemon behavior change. (Groups in commit `3f924b7`, which shipped unversioned.)

### Changed
- **The mic-permission wrapper app is renamed `ZeebotTalk.app` → `RealTimeTalk.app`**, bundle identifier `ai.openclaw.zeebottalk` → `ai.openclaw.realtimetalk`, to match the daemon / repo / LaunchAgent naming. **This is a new app identity to macOS:** after rebuilding and repointing the LaunchAgent's `ProgramArguments`, Microphone access must be re-granted once (System Settings → Privacy & Security → Microphone, or launch `RealTimeTalk.app` from Finder once to trigger the prompt) — voice input stays dead until then. The stale "ZeebotTalk" row in that list can be removed afterward (`tccutil reset Microphone ai.openclaw.zeebottalk`).

### Fixed
- **`ZeebotTalk.app` wrapper orphaned the daemon on `launchctl bootout`.** The Swift wrapper didn't forward `SIGTERM`/`SIGINT` to its Python child, so unloading the LaunchAgent left the daemon reparented to `launchd` (PID 1) — still holding port 19000 and the mic — and the next launch crash-looped on `Address already in use`. The wrapper now forwards a graceful terminate to the child (3s grace, then `SIGKILL`) and re-raises the original signal so `launchctl kickstart -k`'s respawn still works. Verified live: `bootout` now brings the daemon fully down within ~15–20s with no manual `pkill`.
- **`RealTimeTalk-build-wrapper-mac.sh` icon step no longer hard-fails without librsvg.** Falls back to macOS `sips` (native SVG decode on macOS 13+) when `rsvg-convert` is absent, and a failed `brew install librsvg` just skips the custom icon instead of aborting the build.
- **Build script executed backticked commands from its own Swift comments.** The `launcher.swift` heredoc is unquoted (needs `$SKILL_DIR` etc. expansion), and comments added in `3f924b7` contained `` `launchctl …` `` in backticks — the shell ran them (harmlessly, no args) at every build. Backticks removed from those comments.

### Added
- **README: "Disabling RealTimeTalk (make it inert)"** — `launchctl bootout` + `launchctl disable` to stop it now and across reboots without uninstalling, verification commands, and re-enabling (`launchctl enable` must precede `bootstrap`).
- **`RealTimeTalk-toggle.sh restart`** now does `bootout` + `bootstrap` (with a retry loop for launchd's transient teardown error) instead of `kickstart -k`, so edits to the plist (device flags, persisted `--mic-gate`) are actually picked up.

## [3.18.0] — 2026-08-28

Kept in lockstep with the [Pi fork](https://github.com/w2ayz/openclaw-RealTimeTalk)'s v3.18.0 — same change, released on both at once (Mac was on 3.17.0, Pi on 3.17.1; both land on 3.18.0).

### Changed
- **`/voice-enroll`: the "Clear this device's profile" button is now separated from Save/Test into its own red-bordered "Danger zone" card**, with a line explaining what clearing costs (re-recording all three samples). Previously it sat inline right next to Save, one slip away from wiping an enrolled profile.
- **Clearing a profile now asks for confirmation inline instead of via a native `confirm()` dialog.** Clicking any Clear button (active device, radio profile, or a row under "Other enrolled devices") swaps it in place for a "Delete voice profile for …? This can't be undone." prompt with explicit **Yes, clear** / **Cancel** buttons; only "Yes, clear" issues the `/voice-enroll/clear` request. The native `confirm()` was replaced partly because it can wedge headless/automated browser sessions.

## [3.17.0] — 2026-08-20

Jumps straight from 3.15.0 to 3.17.0 to match the [Pi fork](https://github.com/w2ayz/openclaw-RealTimeTalk)'s version number — same precedent as the 3.12.6→3.14.0 jump: no standalone 3.16.0 ever existed on this fork, this port brings across both Pi's v3.16.0 feature and its v3.17.0 fixes in one commit.

### Added
- **Continue / Replay / Cancel buttons** on the dashboard's paused banner, replacing the old single Continue link (which replayed the whole message from the top regardless of what "Continue" implied). Continue now does a real resume: `speak()` estimates how far into playback it got when interrupted (from the same 50ms-tick position the barge-in monitor already tracks), maps that to a character offset in the text, and rounds back to the start of whichever sentence was in progress (`_sentence_start_before()`) — so it picks up close to where it left off instead of replaying everything. Replay plays the whole message again from the top (the old Continue behavior). Cancel discards the paused state with no replay. Deliberately not named `/restart` — that path already exists (nav bar) for restarting the RealTimeTalk daemon itself via `launchctl kickstart`, and since `do_GET`'s `elif` chain matches whichever handler is defined first, reusing it would have silently shadowed the new route.

### Fixed
- **`/speak` never saved resume state.** The endpoint called `speak()` without `resumable=True`, so an interrupted `/speak` readout had nothing for Continue/Replay to act on — silent no-op on both buttons for that content. Now passes `resumable=True`, matching the main conversational reply.
- **Two concurrent `speak()` calls raced on shared state.** `_is_speaking` and `_http_interrupt` are single global flags with no serialization between calls; two overlapping `speak()` calls (e.g. two `/speak` requests close together) could have the shorter one's cleanup clear `_is_speaking` while the longer one was still playing, and both writing `_paused_speech` unpredictably. `speak()` is now serialized behind a module-level lock so a second item waits for the first to fully finish before it starts.
- **A queued item could auto-play over an unresolved pause and wipe it.** Same lock also holds a new `speak()` call back entirely while `_paused_speech` is set (re-checked after each lock acquisition, not just once), so an unrelated item queued behind an interrupted reading can't start — and finish normally, clearing the still-unresolved pause as a side effect — before the pause is resolved via Continue, Replay, or Cancel.
- **Stop was silently deferred for the first second of any reply.** The acoustic-coupling calibration guard's `continue` skipped straight past the `_http_interrupt` check for its full `INTERRUPT_GUARD_TICKS` window, so clicking Stop early did nothing until the guard ended. The explicit interrupt check now also runs during the guard window; only the mic-based auto-barge-in threshold stays gated by it.
- **`/continue` silently no-op'd whenever RTT was asleep.** It routed playback through `sess._resume_from_http()`, which needs a live `RealtimeSession`; `session_ref[0]` is `None` until the device has actually been woken once, so any `/speak` readout interrupted while asleep (the common case) made the button do nothing with no error. `/continue` and the new `/replay` now call `speak()` directly in a plain thread, the same pattern `/speak` already used, with no session dependency. `_resume_from_http()` removed as dead code.
- **A voice-triggered reply could get read aloud twice.** After using `/speak` to read something aloud on a voice turn, Zeebot's own normal reply for that turn was *also* spoken automatically on top of it — any non-empty reply on a voice turn gets voiced, not just a long one. Now tracked structurally: `_speak_used_this_turn` records whether `/speak` fired during the current turn, and if so the turn's reply is logged to the dashboard as a de-emphasized status line (same styling as other system/meta entries) instead of being spoken.
- **Mic audio wasn't muted (at capture time) during `/speak`/Continue/Replay playback.** Only `self._busy` gated whether mic input got forwarded to OpenAI's transcription API, and those paths never set it (unlike a normal reply), so Zeebot's own voice kept getting streamed and transcribed — wastefully, though harmlessly, since a separate downstream check (`_is_speaking`) already discarded any resulting transcript before acting on it. Mic callback now also checks `_is_speaking` directly, closing the gap for all speaking paths without touching `_mic_level_current` (updated earlier in the same callback), so voice barge-in during any of them is unaffected.

## [3.15.0] — 2026-08-19

### Fixed
- **`/speak?text=...` crashed on every call.** This local-only endpoint —
  lets any process on the machine (an OpenClaw agent, a script, etc.) push
  arbitrary text through the normal `speak()` TTS pipeline on demand,
  independent of the voice conversation flow — called an undefined
  `_json(self, code, obj)` helper. The `speak()` call itself still fired
  correctly (confirmed live: the text was actually spoken), but the
  handler then crashed trying to send the JSON confirmation response, so
  every caller saw a reset connection with no way to tell the call had
  actually worked. Added the missing helper — named `_send_json`, not
  `_json`: dozens of unrelated branches elsewhere in the same `do_GET`
  method do `import json as _json` as a local module alias, and Python
  treats any name assigned anywhere in a function as local to the whole
  function, so a helper literally named `_json` gets shadowed by those
  (unreached) local imports and hits the identical `UnboundLocalError` —
  confirmed live this was the actual second failure mode.

### Added
- **README.md / DEPLOYMENT.md**: documented `/speak` under "Control" /
  "Day-to-day control", including the exact `TOOLS.md` snippet to add to
  an OpenClaw agent's workspace so it knows the capability exists and
  reaches for it when a keyboard-typed request should be delivered back
  through RTT's voice instead of as text — e.g. "look into X and read me
  what you find." Verified live end-to-end: OpenClaw calling `/speak`
  after finishing a text-triggered task, RTT speaking the result.

## [3.14.0] — 2026-08-18

### Fixed
- **Dashboard flashed the whole page every ~3 seconds.** The page used
  `location.reload()` on a 3s timer to keep the state pill, nav, device
  panel, banner, and conversation log fresh — a full reload re-fetched
  Google Fonts/CSS and repainted everything from scratch each time.
  Ported from Pi v3.12.6: factored the dynamic pieces out of the
  full-page render into a shared `_dashboard_dynamic()` helper, added a
  `/dashboard-frag` JSON endpoint backed by it, and rewrote the client-side
  timer to poll that endpoint and patch only the changed elements in
  place. Adapted (not a direct copy) to this file's own device-banner/
  hover-hint logic, which differs from Pi's — Mac shows button hints in a
  dedicated `#hzone` element rather than overwriting the banner's text, so
  the hover-hint listeners were switched to event delegation (survive the
  nav being replaced every poll) and now also pause the poll itself while
  hovering, so a tooltip or the hovered button isn't yanked out from
  under the cursor mid-display. Verified live: `/dashboard-frag` returns
  correct state/HTML fragments and updates in step with real daemon state
  changes (confirmed via /wake and /sleep).
- **Voice enrollment recording failing after a device disconnect** (stale
  in-process device index). `_fresh_device_label_and_resync()` — the
  self-heal that keeps the dashboard's device display accurate after a
  hot-unplug — wrote a fresh-SUBPROCESS-resolved device index directly
  into `_selected_input_device[0]`/`_selected_output_device[0]`, the same
  globals used to actually open the live InputStream/record audio
  in-process. Subprocess and in-process PortAudio device numbering aren't
  guaranteed to match once this process's own cache is stale. Confirmed
  live: after AIOC was unplugged, the dashboard correctly displayed "USB
  PnP Sound Device (#1)", but the daemon was stuck in a permanent
  crash-reconnect loop (`Invalid number of channels [PaErrorCode -9998]`)
  because this process's own index 1 pointed at a different physical slot
  with a different channel count. Voice enrollment recording hit the
  identical bug (`_record_pcm_blocking` defaults to the same global).
  Fixed by re-resolving by NAME via the existing in-process
  `_resolve_device_by_name()` (matches `/device-set`'s already-proven
  pattern), with a reinit-and-retry fallback, instead of trusting the
  fresh subprocess's index number directly.
- **DTMF wake from Monitoring left the dashboard stuck showing
  Monitoring.** Ported from Pi v3.12.4/v3.12.5. `_dtmf_force_active`'s
  handling (in both `_send_mic` and its `_handle_transcript`
  belt-and-suspenders copy) set `self._active=True` without clearing
  `self._monitoring`, unlike every other wake path — so DTMF `123`
  received while in Monitoring (e.g. after DTMF `456`) left the session
  active+monitoring simultaneously. Also clears the persisted monitoring
  flag in the WAKE digit handler so a reconnect doesn't restore it.
  Verified live: `456` then `123` now correctly logs "Monitoring
  stopped" / "Voice activated" and the dashboard's Monitor button returns
  to OFF.

## [3.13.0] — 2026-08-18

### Added
- **DTMF remote control**, ported from Pi's always-on `_dtmf_listener` thread
  (previously Mac only had `dtmf_monitor.py`'s standalone training/monitor
  CLI, with no live wiring back into the daemon). Transmit a digit sequence
  over the radio to control sleep/wake/monitor state without touching the
  dashboard: `123` Wake (goes fully Active), `321` Sleep (Silent, still
  connected), `987` Deep Sleep (disconnects from OpenAI immediately, skips
  the 10-min idle wait), `789` Wake-Silent (reconnects from Deep Sleep into
  Silent — NOT Active), `456`/`654` Monitor ON/OFF. Runs unconditionally
  whenever a radio interface is connected, decoding via the shared AIOC RX
  tap (same one Monitor/EchoTest already use) rather than opening a third
  independent stream. Requires DTMF profiles already trained via
  `dtmf_monitor.py --train` — silently disabled if none exist.

### Fixed
- **DTMF digit decode was too slow for real multi-digit sequences when
  running inside the full daemon**, even though decode logic is otherwise
  identical to `dtmf_monitor.py`'s own proven Goertzel/profile-matching
  algorithm. `dtmf_monitor.py`'s standalone process (only 3 threads) caught
  every digit; the in-daemon listener — competing for the GIL with the
  asyncio loop, WebRTC AGC, HTTP server, and other radio threads — dropped
  digits under the same fast keying, confirmed live. Root cause: the
  Goertzel recurrence is a raw Python loop (can't vectorize), run twice per
  candidate digit for all trained digits; at native 48kHz that's ~115,000
  loop iterations per decode attempt, up to 40/second while squelch is
  open — enough to fall behind under real contention. Fixed by decimating
  to ~8kHz before Goertzel (frequency resolution comes from the 100ms
  window's *duration*, not its sample rate, so this doesn't lose
  discriminating power between DTMF tones) — the same mitigation Pi's own
  `_dtmf_listener` already uses, for the same reason.
- **The middle digit of a fast 3-digit sequence was still getting dropped**
  even after the decimation fix, e.g. `789` decoding as `7,9` with no `8`.
  The decoder required a digit to read identically for 3 consecutive 25ms
  polls (75ms) before accepting it; a digit sandwiched between two
  transitions often didn't get 75ms of clean tone before the next one
  started. Reduced to 2 consecutive polls (50ms) — confirmed live this
  reliably catches all three digits of `789`/`987`/`123`/`321`/`456`/`654`
  transmitted at normal keying speed, still enough of a debounce to reject
  noise.

## [3.12.0] — 2026-08-13

Version-number alignment with the [Pi fork](https://github.com/w2ayz/openclaw-RealTimeTalk)
— no functional changes here. The Pi fork ported this session's applicable
fixes (owner-only wake-confirmation skip, the `strip_markdown()` backtick
bug, the self-interrupt threshold decay fix) and bumped to v3.12.0 to match;
this repo jumps its own counter from 3.9.3 to the same number so `vX.Y.Z`
means the same release point on both platforms going forward. Mac-specific
work from this session (ElevenLabs-as-primary, CJK unit reading, the LG
ULTRAWIDE output blocklist) doesn't apply to the Pi fork and stays as-is here.

## [3.9.3] — 2026-08-12

Owner-only wake UX, TTS text fidelity (dropped/mispronounced numbers,
English leaking into Chinese replies), and a self-interrupt threshold
that decayed over long replies until it falsely triggered on Zeebot's
own voice. Also switches ElevenLabs to the primary TTS engine for all
replies (previously CJK-only), model `eleven_v3`.

### Changed
- **Owner-only mode skips the wake confirmation round-trip.** Previously
  every wake phrase — even in owner-only mode — got a "Yes?" and waited
  for a second confirming utterance before activating, to filter
  unauthenticated false-positives. Once voice biometric verification
  already confirms the speaker is the enrolled owner, that confirmation
  step is redundant; owner-only now activates immediately on a verified
  wake phrase.
- **ElevenLabs is now the primary TTS engine for every reply**, not just
  CJK text. Default voice/model: `eleven_v3` / "Lily - Velvety Actress".
  OpenAI TTS remains the fallback on network/key failure.

### Fixed
- **`strip_markdown()` deleted backtick-wrapped content instead of
  keeping it.** Unlike the adjacent bold/italic regexes (which correctly
  preserve inner text via a capture group), the backtick regex replaced
  the whole span — including its content — with an empty string. Replies
  routinely wrap numeric values in backticks (e.g. `` `72°F` ``), so
  temperatures, percentages, and other figures were being silently
  erased from spoken replies entirely rather than mispronounced.
- **Percent/degree symbols now spelled out before TTS**, since `eleven_v3`
  skips ElevenLabs' usual automatic text normalization and read raw `%`/
  `°F`/`°C` incorrectly. New `_preprocess_units()`, mirroring the existing
  `_preprocess_zh_time()`/`_preprocess_acronyms()` pipeline. Branches on
  language like `_preprocess_zh_time`: Chinese-language replies get
  Chinese unit words (`华氏度`/`摄氏度`/`百分之`, with `百分之` correctly
  placed before the number per spoken word order) instead of code-switching
  into English mid-sentence (previously "白天最高大概 72 degrees
  Fahrenheit"); everything else gets spelled-out English.
- **Self-interrupt threshold silently decayed below its own guard
  measurement on long replies**, eventually causing an ordinary loud
  syllable in Zeebot's own voice to falsely trigger a "someone spoke"
  interrupt. Root cause was two-fold: the continuous EMA-based coupling
  tracker (added in Pi's v3.8.0 port) updated from any tick above a flat
  200-sample floor, including quiet passages where the mic/output ratio
  is dominated by room noise floor rather than real echo; and even after
  gating that, the initial guard-period measurement is a max-over-max
  ratio across a full second — statistically always ≥ any later per-tick
  sample — so unclamped continuous tracking would still trend downward
  over any long-enough reply. Fixed by requiring learning ticks to be
  comparably loud to the reply's peak (≥30%), and by never letting the
  threshold drop below its guard-measured baseline (it can still rise if
  echo genuinely gets louder later in the reply). Confirmed live: before
  the fix, threshold decayed 25-72% within seconds and triggered false
  interrupts on 20-25s replies; after, three consecutive long replies
  (20s/37s/83s) played through with zero false interrupts.

## [3.9.2] — 2026-08-12

Mac-only patch. Adds configurable agent name and wake phrase so each
deployment can brand the daemon to its local OpenClaw agent (e.g. Grogu,
Aria, Zeebot) without editing source. The default remains **Zeebot**,
preserving full backwards compatibility for existing installs that don't
pass the new flags.

### Added
- **`--agent-name <name>` flag.** Sets the agent's display name in the
  dashboard HTML, conversation log, startup log message, and all
  voice-command phrase sets (wake, sleep, monitor, continue,
  owner-only). Default: `Zeebot`.
- **`--wake-phrase <phrase>` flag.** Overrides the primary wake phrase.
  Optional — omit it and the wake phrase derives automatically as
  `<name> wake up`. When supplied, `<name> wake up` is kept as an
  additional recognised phrase alongside the override, so the natural
  form always works regardless of what custom phrase is configured.
- **Installer prompts for agent name and wake phrase.** The installer
  now asks for both after the device prompts (press Enter for
  defaults). The chosen values are written as `--agent-name` /
  `--wake-phrase` flags directly into the LaunchAgent plist — no
  source editing required per deployment.
- All phrase sets rebuilt at startup from the configured name: `WAKE_PHRASES`,
  `SLEEP_PHRASES`, `MONITOR_ON_PHRASES`, `MONITOR_OFF_PHRASES`,
  `CONTINUE_PHRASES`, `OWNER_ONLY_ON_PHRASES`, `OWNER_ONLY_OFF_PHRASES`.
  Name-agnostic phrases (e.g. `"real time talk on"`) are preserved as-is.

### Fixed
- `EXTRA_ARGS[@]: unbound variable` in the installer when all prompts
  were left blank (system defaults selected). Root cause: bash 3.2's
  `set -u` treats an empty array as unbound. Fixed with the standard
  bash 3.2-safe expansion idiom:
  `"${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"}"`
- "Session active — speak now (routed through **Zeebot** / OpenClaw)"
  startup log line was hardcoded; it now uses the configured agent name.

### Deployment notes
- **Existing installs:** no action required — `--agent-name` defaults to
  `Zeebot`, behaviour is identical to 3.9.1.
- **To switch agent name post-install:** edit the LaunchAgent plist to
  add `--agent-name <name>` (and optionally `--wake-phrase`) to
  `ProgramArguments`, then do a full `bootout`+`bootstrap` (not
  `kickstart`). See DEPLOYMENT.md §8.

---

## [3.9.1] — 2026-08-12

Radio Mode — the AIOC ham-radio dongle support explicitly deferred in
3.8.0's "Not ported this round". Digirig Mobile is not included: its CM108
codec reports a generic product string that collides with unrelated USB
mics, needing IOKit-based USB topology correlation to disambiguate that
this port doesn't attempt (see `radio_interfaces.py`'s module docstring).

### Added
- **Radio Mode.** Toggle on the Calibrate page routes STT input from the
  AIOC's audio-in and TTS replies out over the AIOC's audio-out, keyed by
  PTT (DTR line). Auto-enables on AIOC plug-in and auto-disables on
  unplug, with a manual override that sticks until the next unplug/replug
  cycle. New files: `radio_interfaces.py` (interface registry, PTT/audio
  device resolution, `SquelchTracker`), `dtmf_monitor.py` (standalone
  DTMF Mon/Train/Retrain CLI, launched from the dashboard).
- **Radio-aware AGC.** Radio Mode routes mic capture through the numpy
  RMS+tanh leveler instead of WebRTC AGC — `webrtc_noise_gain`'s Mac
  binding has no per-effect toggles to replicate Pi's PipeWire config
  (disabling VAD/transient-suppression/AEC for radio audio), and the
  leveler sidesteps the problem by not having those effects to begin with.
- **Monitor.** Live RX passthrough (radio audio in → any speaker), with a
  per-device picker in the Audio Devices table. Software gain (AIOC's RX
  output measures ~-48dBFS idle).
- **EchoTest.** Detects an incoming transmission via squelch, records it,
  replays it back on-air via PTT.
- **DTMF Mon/Train/Retrain**, ported from Pi's `dtmf_monitor.py` —
  Goertzel tone detection against learned per-digit profiles, launched in
  Terminal.app from the Calibrate page.
- **Radio Voice Profile.** Dedicated enrollment section (separate from the
  per-device flow generalized in 3.8.0) that records directly from the
  AIOC regardless of which device is currently selected for the main mic
  — matches Pi's fixed Mic/Radio layout without requiring a device switch
  first.
- Play Test loop routes over PTT when Radio Mode is on, or to the
  Monitor's current target when Monitor is on, matching Pi's priority
  order.

### Fixed
- `_record_pcm_blocking` (voice enrollment/test) never passed an explicit
  `device=` to `sd.rec()`, so it silently used the OS-wide default input
  regardless of Radio Mode's input switch.
- Output device selection (`/device-set`, the device status panel) trusted
  a raw CoreAudio index that isn't stable across reinit/hot-plug cycles —
  AIOC's identically-named input/output entries made this concretely
  wrong (an output stream landing on the input-only entry, 0 channels).
  Resolution is now name-based, verified against a fresh subprocess device
  query rather than this process's own cache, which does not reliably
  notice a device has disconnected.
- A cluster of PortAudio/CoreAudio concurrency issues surfaced by Radio
  Mode's background watchdogs, consolidated behind one process-wide
  reentrant lock (`_audio_open_lock`) around every native stream
  open/close and `sd._terminate()`/`_initialize()` call: concurrent reinit
  from two independent recovery loops (segfault), a resource leak from an
  earlier fix that skipped cleanup on a vanished device (which then
  permanently blocked reopening), and an 8s startup grace period so the
  hot-plug watcher's auto-enable can't race the session's own first mic
  stream.

### Known limitations
- The AIOC HID config protocol (`detect_hw_variant`, hardware-revision
  labeling) needs `DYLD_LIBRARY_PATH` set at process launch for the `hid`
  package's native loader — now included in the LaunchAgent plist
  template's `EnvironmentVariables`. Setting it via `os.environ` *after*
  process start does not retroactively affect ctypes' library search, so
  it has to be set at exec time; a launcher that execs the daemon as a
  child process (see `RealTimeTalk-build-wrapper-mac.sh`) still passes
  this through correctly as long as it forwards its own inherited
  environment rather than constructing a stripped one from scratch.
  Cosmetic only either way — PTT/audio routing/DTMF do not depend on it.
- **If you edit the LaunchAgent plist directly**, `launchctl kickstart -k`
  restarts the process but does not reload a changed plist file from
  disk — use `launchctl bootout gui/$(id -u)/ai.openclaw.realtimetalk`
  followed by `launchctl bootstrap gui/$(id -u) <plist path>` to pick up
  edits (confirmed live: a `kickstart -k` after adding
  `DYLD_LIBRARY_PATH` to the plist kept running the old environment
  definition for over an hour of otherwise-successful restarts).

## [3.8.0] — 2026-07-29

Version number tracks the Pi release this port draws from, same convention
as every previous Mac bump. Pi caught up fast (v3.0.1 → v3.9.1 in 9 days),
almost entirely built around a new Radio Mode hardware layer — this release
covers the Pi v3.8.0 concepts, generalized. Pi v3.8.0's own headline feature
was "separate voice profile for Radio mode"; Mac has no radio hardware, but
the underlying problem (a voice embedding enrolled on one audio path not
matching reliably on a different one) applies just as much to switching
between a USB mic, a Bluetooth headset, or an iPhone Continuity mic. Plus
the two other Pi v3.8.0 improvements, which port directly as-is. The rest of
Pi's v3.1.0-v3.9.1 range (Radio Mode itself: AIOC/Digirig, PTT, DTMF,
EchoTest) is intentionally not in this release — see "Not ported" below.

### Added
- **Per-device voice profiles.** Owner-only verification now supports an
  enrolled profile *per input device* instead of exactly one — generalizes
  Pi's `radio: bool` parameter (mic vs. radio) to an arbitrary device-name
  key, following the same dict-keyed-by-device-name pattern Mac's speaker
  calibration already uses (`_cal_store`). `_verify_speaker` resolves which
  profile to score against from whichever input device is currently active,
  automatically — no manual mode switch needed.
- `/voice-enroll` now always enrolls/tests against the currently active
  input device (labeled by name) and lists any other already-enrolled
  devices with a per-device Clear button, instead of a fixed two-profile
  (mic/radio) layout.
- Dashboard fail-open banner and the Calibrate page's Voice ID button both
  name the specific device that's missing a profile, rather than a generic
  "no profile" message.
- `/status` reports `enrolled_devices: [...]` and `current_device` instead
  of a single `enrolled` bool.
- One-time migration: the old single-profile file
  (`rtt_voice_profile.json`) is adopted into the new per-device store
  (`rtt_voice_profiles.json`) under whichever input device is active at
  first boot after this update, then archived as `.migrated` rather than
  deleted.
- **Continuous echo-coupling tracking during TTS playback** (Pi v3.8.0):
  the self-interrupt threshold used to be frozen from a 1-second guard
  window at the start of each reply; it now keeps an EMA of the
  output/mic coupling ratio for the whole reply, so a long or unevenly-loud
  response doesn't drift out of range of a threshold set from its first
  second. Ticks that already look like a real barge-in are excluded from
  the running estimate. New `SPEAK_COUPLING_EMA = 0.15` constant.

### Changed
- **Compact dashboard nav** (Pi v3.8.0 CSS): nav button padding/font-size
  trimmed across all breakpoints so the full button row (Wake, Sleep,
  Monitor, Multi-lang, Owner Only, Clear Log, Restart, Gateway Reset)
  reliably fits on one line instead of occasionally wrapping — Mac hit the
  same width problem Pi did once Owner Only was added.

### Not ported this round
The rest of Pi's v3.1.0-v3.9.1 range is the Radio Mode hardware layer
(AIOC/Digirig ham-radio dongles, PTT, DTMF, EchoTest) — scoped separately;
see the project plan for the macOS port's open risks (Digirig's audio
device disambiguates cleanly on Linux via ALSA `usbid`, with no direct
macOS equivalent yet) before that lands.

---

## [3.0.1] — 2026-07-20

### Changed
- **Moved the `Voice ID` button** from the dashboard nav to the Calibrate
  page (next to the Headset/Speaker/Auto mode buttons) — enrollment is a
  one-time/rare action, not something used every day. `/voice-enroll` itself
  is unchanged; its "back" link now points to `/calibration` instead of
  `/dashboard`. The `Owner Only`/`Everyone` toggle stays on the dashboard
  since it's the frequently-used control. Button color reflects owner-only +
  enrollment state (red = owner-only requested but not enrolled, green =
  owner-only active, blue = enrolled but everyone-mode, gray = nothing set
  up yet) — same logic Pi uses.

---

## [3.0.0] — 2026-07-20

Ports the Raspbian build's v3.0.0 speaker verification (owner-only mode) to
the Mac fork. Behavioral major, matching Pi's own version bump: enabling
owner-only mode intentionally rejects voice input previously accepted.

### Added
- **Speaker verification (owner-only mode)**: when enabled, every voice
  transcript's matching audio segment is embedded with a bilingual (EN/ZH)
  speaker-recognition model (3D-Speaker CAM++ zh-en, via `sherpa-onnx`) and
  compared against an enrolled profile by cosine similarity. Non-matching
  speech is silently ignored and logged with its similarity score. Gates
  *everything* downstream in `_handle_transcript` — wake-confirmation
  replies, wake/sleep phrases, monitor toggles, the owner-mode toggles
  themselves — not just the final agent routing.
- **Voice enrollment** at `/voice-enroll`: records three 5s samples (English,
  Chinese, free speech) via `sd.rec()`, embeds each, saves the mean +
  per-sample embeddings to `rtt_voice_profile.json`. **Test my voice** button
  reports a live similarity score against the enrolled profile.
- **Dashboard**: Owner Only/Everyone toggle button, Voice ID enrollment link,
  `👤` label in the device panel, amber banner when owner-only is requested
  but no profile/model is available (fails open — accepts all speakers rather
  than going silent).
- **Voice commands**: "only listen to me" / "只听我的" (enable), "listen to
  everyone" / "听大家的" (disable) — both already owner-gated, so once
  owner-only is on, only the owner can turn it off by voice (dashboard button
  is the fallback).
- New HTTP endpoints: `/ownermode`, `/ownermode/on`, `/ownermode/off`,
  `/ownermode/threshold?value=N`, `/voice-enroll`, `/voice-enroll/record`,
  `/voice-enroll/save`, `/voice-enroll/test`, `/voice-enroll/clear`.
  `/status` now reports `owner_mode`, `enrolled`, `spk_threshold`.
- New CLI flag `--spk-threshold` (cosine pass mark override, default 0.50).
- Threshold, mode, and enrolled profile all persist across restarts
  (`rtt_voice_mode.json`, `rtt_voice_profile.json` in `~/.openclaw/workspace/`).

### Setup
Requires `./venv/bin/pip install sherpa-onnx` and the ~28 MB 3D-Speaker model
downloaded to `~/.local/share/rtt/speaker/` — see README for the exact
command. Missing library or model degrades to accept-all-speakers with a
dashboard warning, not a crash or a silent lockout.

### Known risk — not yet resolved by live testing
`_record_pcm_blocking()` (enrollment/test recording) opens a **second**
`sd.rec()` input stream on the same device while `RealtimeSession` already
holds a persistent `sd.InputStream` open for live transcription. Verified in
isolation (model load, embedding computation, profile save/load round-trip,
mode persistence — all pass against synthetic audio outside the live daemon).
**Not yet verified**: whether the USB mic in use allows two simultaneous
open streams, and real voice-vs-voice discrimination (synthetic noise can't
validate that only real speech comparison can). Needs an interactive pass
through `/voice-enroll` on the running daemon.

### Not ported (Pi/PipeWire-specific)
DTMF-bypasses-verification note from Pi's README doesn't apply — Mac has no
DTMF. `journalctl`-based score log-tailing replaced with
`RealTimeTalk-toggle.sh log` in the docs.

---

## [2.11.0] — 2026-07-20

Ports the Raspbian build's v2.0.2 → v2.11.0 improvements to the Mac fork,
skipping Linux/hardware-specific and openWakeWord-dependent items (see
"Not ported" below). Version number jumps to match the Pi release it was
ported from, not ten Mac-specific releases.

### Added
- **ElevenLabs multilingual v2 TTS** (`_elevenlabs_tts_to_mp3`) for Chinese and
  mixed Chinese/English replies — voice "Rachel", sent as one full-text call so
  the voice doesn't switch mid-reply. Falls back to OpenAI TTS
  (`tts-1-hd`/nova), then macOS `say`, on failure or if no key is configured.
  Key read from `talk.providers.elevenlabs.apiKey` in `openclaw.json` via new
  `load_elevenlabs_key()` (shares SecretRef resolution with `load_openai_key()`
  through new `_resolve_provider_api_key()`).
  **Known issue**: the configured ElevenLabs account is on the Free plan, which
  returns HTTP 402 for premade/library voices (including "Rachel") via the
  API — Free-tier API access is limited to voices you've cloned yourself. Until
  the plan is upgraded (Starter+) or `ELEVENLABS_VOICE_ID` is pointed at an
  owned voice, every call falls through to OpenAI TTS. The fallback chain
  handles this correctly (verified — no crash, no silence), it just means the
  ElevenLabs improvement is not yet actually in effect.
- **Wake confirmation step**: wake phrase in Silent/Monitoring now prompts
  "Yes?" instead of activating instantly. Confirmed by an affirmative reply
  (`yes`, `yeah`, `ok`, `sure`, `wake up`, `yes please`, `好`, `是`, …) or a
  repeated wake phrase within 15s; anything else is logged as a mis-fire and
  Zeebot stays silent. The dashboard `/wake` button still bypasses confirmation
  for immediate activation.
- **`_persist_active`**: Active (voice-routing) state now survives the 60-min
  OpenAI session reconnect, matching the existing `_persist_monitoring` /
  `_persist_multilang` pattern. Previously a session recycle silently dropped
  the user back to Silent with no indication.
- **Sleep-state persistence** (`rtt_sleep_state.json`): SLEEPING now survives a
  daemon/service restart — on restart the daemon waits for `/wake` instead of
  reconnecting to OpenAI immediately.
- **Monitor button works from SLEEPING**: previously a no-op when no session
  was live; now pre-arms Monitoring and wakes, so the new session starts in it.
- Stale-reply guard: the status-token → `chat.history` fallback now rejects a
  reply identical to the last one it already delivered (agent hadn't produced
  a new response yet).
- Punctuation-only transcripts (e.g. `"..."`) are now dropped explicitly —
  previously they slipped past the short-word guard (empty string has zero
  words, not one) and got routed to Zeebot as blank queries.

### Changed
- `AGENT_TIMEOUT_S` 60 → 90.
- Short-word noise guard: single non-command words under 9 characters (was 6)
  are dropped; whitelist extended with `right`, `great`, `thanks`, `please`,
  `repeat`, `exactly`, `correct`, `alright`.
- Monitoring mode no longer resets the auto-sleep idle clock — it's passive
  capture and must not block auto-sleep from firing (previously monitoring
  activity kept resetting `_last_interaction`, the opposite of the intended
  behaviour).

### Not ported (Linux/hardware-specific or openWakeWord-dependent)
AIOC ham radio integration, DTMF wake/sleep state machine, PipeWire AGC
profile switching — all Pi-hardware-specific. openWakeWord-driven wake
detection/confirmation, mic-level-during-sleep, and the mic-gate
auto-calibration reconnect fix — all depend on OWW's always-on local listener
thread, which the Mac build doesn't run. Bluetooth `paplay` fix — PipeWire-
specific. Speaker-echo auto-calibration UI fixes — the Mac dashboard's
calibration flow already updates fields immediately on response, not on a
polling tick, so the underlying Pi bug doesn't reproduce here. **v3.0.0
speaker verification (owner-only mode) — excluded, not part of this pass.**

---

## [2.0.2] — 2026-05-23

### Fixed
- **Auto-sleep idle watcher overhauled** to match Debian reference build:
  - Renamed `_auto_sleep_watchdog` → `_idle_watcher(ws)` and passes the live
    WebSocket; calls `await ws.close()` directly so the `async with` context in
    `run()` exits cleanly — no `_sleep_event` side-channel needed.
  - **Critical bug**: removed `if not self._active: continue` guard that
    prevented the watcher from firing in SILENT and MONITORING states. The watcher
    now runs against all states (ACTIVE, SILENT, MONITORING).
  - Disabled only when `multilang != "off"` (non-English sessions stay alive
    indefinitely, matching Debian behaviour).
  - Idle clock (`_last_interaction`) seeded in `main()` before the first session
    starts, not inside the watcher, so the clock is correct from daemon boot.
  - HTTP `/wake` now stamps `_last_interaction` on both paths (sleep-reconnect
    and live-session wake) so pressing Wake fully resets the idle countdown.
- Dashboard shows **SLEEPING** state pill (warm-grey) while disconnected from
  OpenAI due to auto-sleep, distinct from SILENT (connected but inactive).

---

## [2.0.0] — 2026-05-23

### Breaking changes
- **OpenAI TTS** replaces Edge TTS as the primary synthesis engine. Mixed
  Chinese/English is now handled natively in a single API call without
  script-splitting. Edge TTS dependency is retained but unused by default.
- `sess._multilang` is now a `str` (`"off"` | `"en-zh"` | `"whitelist"` |
  `"any"`) instead of a `bool` — callers that read it as a bool need updating.

### Added
- **Auto-sleep watchdog** (`_auto_sleep_watchdog`): goes silent after 10 min
  (`AUTO_SLEEP_SECS = 600`) of no user→LLM interaction. Resets monitoring and
  multilang mode. Timer stamps on every query, wake phrase, and active
  monitoring capture.
- **`_clear_audio_buffer` flag**: set when TTS is interrupted mid-sentence;
  `_send_mic` sends `input_audio_buffer.clear` to OpenAI before the next mic
  chunk so stale VAD audio does not generate a spurious post-interrupt
  transcript.
- **`_persist_monitoring` / `_persist_multilang`** module-level lists: preserve
  monitoring and multilang state across the 60-min OpenAI Realtime session
  reconnect. `RealtimeSession.__init__` reads these instead of resetting to
  defaults.
- **Multi-language 4-state cycle** (`off` → `en-zh` → `whitelist` → `any`):
  `off` = EN/ZH only with auto-sleep; `en-zh` = EN/ZH but auto-sleep
  suppressed; `whitelist` = languages in `MULTILANG_WHITELIST_LANGS`; `any` =
  all pass. `/multilang` cycles through the four states and persists.
- **`_is_in_multilang_whitelist()`**: Unicode script range detection (Hangul,
  Kana, Arabic, Cyrillic, Devanagari, CJK) plus `langdetect` fallback for
  Latin-script text.
- **Short-word noise guard**: single transcribed words < 6 characters not in
  `_SHORT_CMDS` are dropped before LLM routing (OpenAI Realtime STT sometimes
  hallucinates single words from background noise).
- **CJK↔Latin boundary splitting** in `_normalize()`: inserts a space between
  CJK and ASCII characters so mixed phrases like `"我係wake up"` tokenise
  correctly for phrase matching.
- **Monitoring phrase robustness**: non-ASCII stripped before matching + `"star"`
  added as a `_start_words` alias for "start" (common STT mishear). Bare
  `"monitoring"` alone (≤ 3 words after strip) is treated as ON. Expanded
  `MONITOR_ON_PHRASES` / `MONITOR_OFF_PHRASES` sets.
- **Chinese TTS preprocessing**: `_num_to_zh` / `_zh_numbers` convert ASCII
  digit sequences in Chinese segments to Chinese numerals; `_preprocess_zh_time`
  rewrites `H:MM` patterns to `X点Y分` form before synthesis.
- **Acronym expansion** (`_preprocess_acronyms`): 2–4-letter uppercase codes
  (e.g. `ICN`, `JFK`) are space-separated so TTS reads them letter by letter.
- **Live mic hot-switch** (`_switch_mic_stream`): selecting a mic via the
  dashboard now does a live stream swap without restarting the daemon. The
  `_watch_mic_stream` watchdog timestamp is reset first to avoid a race.
- **Agent timeout** hardened: `asyncio.wait_for` + `asyncio.shield` guard
  `gw.ask()` so a stalled agent raises `TimeoutError` cleanly instead of
  hanging the transcript handler indefinitely.
- **Dashboard hover hints**: `<div id="hzone">` below the device panel shows
  button descriptions on mouse hover; hints fade after 60 s or on mouseleave.
  Button symbols updated to BMP-safe Unicode (✏ ☾ ◎ ⊕) matching the
  [UI-BUTTONS.md](https://github.com/w2ayz/openclaw-RealTimeTalk/blob/main/UI-BUTTONS.md)
  spec from the Debian reference build.
- **Auto-refresh pauses on hover**: replaced `<meta http-equiv="refresh">` with
  JS `setTimeout`/`clearTimeout` so the page does not reload while the cursor
  is over the nav.

### Fixed
- **Monitoring check order** (critical): the monitoring passive-log `return` was
  evaluated *before* wake/sleep/calibrate/monitoring-toggle phrase checks, so
  "wake up" while monitoring was silently dropped. Control phrase checks now
  all precede the monitoring block.
- **Wake phrase exits monitoring**: if `_monitoring` is True when the wake
  phrase fires, monitoring is cleared and voice is activated rather than
  being ignored.
- **Sleep button clears monitoring**: `/sleep` route condition was
  `if sess._active` — monitoring sets `_active=False`, so the button had no
  effect while monitoring. Fixed to `sess._active or sess._monitoring`.
- **"No device change detected" noisy banner**: green banner in the no-change
  branch suppressed (`device_banner = ""`); orange device-change alert still
  appears.
- **PAUSED state display**: PAUSED badge no longer requires `_active=True`;
  speaking banner moved above conversation log for visibility.

---

## [1.3.0] — 2026-05-19

### Added
- **USB mic hot-plug recovery**: `_watch_mic_stream()` watchdog coroutine
  detects when mic callbacks stop for > 4 s, calls `sd._terminate()` /
  `sd._initialize()` to force PortAudio to refresh its device list, resolves
  the device by saved name via subprocess, and reopens the stream — all
  without dropping the OpenAI WebSocket session. Logs "Mic reconnected." in
  the dashboard on success.

### Changed
- `sd.InputStream` switched from `with`-block to manual `start()` / `stop()`
  / `close()` with `try/finally` so the session survives hot-plug without
  a full reconnect.
- Gate calibration multiplier **1.25× → 1.5×** noise floor peak across all
  three calibration paths (voice command, HTTP `/calibrate/run`, `--calibrate`
  CLI). Gives a more comfortable margin above noise spikes; speech (typically
  5–20× above the noise floor) still passes cleanly into the AGC stage.

---

## [1.2.0] — 2026-05-19

### Dashboard redesign
- New design system: **Outfit** (UI) + **JetBrains Mono** (monospace) fonts via
  Google Fonts; shared CSS custom properties across dashboard and calibration page.
- **State pill** in header (next to brand) — colour-coded badge for SILENT /
  ACTIVE / THINKING / SPEAKING / PAUSED / MONITORING with full-opacity border.
- **Nav buttons** restyled as rounded rectangles (radius 8 px) to visually
  distinguish interactive controls from the round status pill; all buttons now
  have hover effects including `.on`-state buttons.
- **Calibrate** button moved to header row next to state pill for faster access.
- **Monitor Off** no longer styled as active when monitoring is off (redundant
  with state pill); `.on` hover rule added for Monitor On when active.
- Device status bar: larger font (12 px), brighter text colour for readability.
- Responsive breakpoints: 15 px / 42 px touch targets on phone ≤ 520 px;
  17 px / 38 px on monitor ≥ 900 px; `viewport-fit=cover` for notched phones.
- **Calibration page** redesigned to match dashboard: same header layout,
  device panel, button palette, SNR table, section headings, and cal mode
  toggles (Headset / Speaker / Auto highlight active choice in accent colour).

---

## [1.1.0] — 2026-05-19

### Added
- Dashboard **interrupt button** on "Zeebot is thinking…" line — cancels
  in-flight `gw.ask()` task via `asyncio.Task.cancel()`.
- Dashboard **✕ Stop** button on "Zeebot is speaking…" banner — stops TTS
  mid-sentence and saves text for resume.
- Dashboard **▶ Continue** button — resumes paused TTS via `/continue` route
  and `RealtimeSession._resume_from_http()`.
- `/interrupt`, `/continue` HTTP routes; `start_http_server` now receives the
  asyncio loop for thread-safe task cancellation.
- `_is_speaking`, `_current_think_task`, `_http_interrupt` global flags for
  cross-thread interrupt coordination.
- Voice commands: **"Zeebot start/stop monitoring"** toggle monitoring mode
  without going through the gateway (`MONITOR_ON_PHRASES` / `MONITOR_OFF_PHRASES`).
- `langdetect` integration for non-EN/ZH filtering of Latin-script hallucinations.
- History fallback for `message`-tool replies: when gateway returns a status
  token ("Sent.", "Done."), daemon fetches real content from `chat.history`
  instead of erroring.
- `__version__` constant in daemon for version tracking.

### Changed
- Wake/sleep/monitor phrases now checked **before** the language gate — fixes
  "Zeebot wake up" being dropped as non-English.
- Dashboard nav reordered: Clear Log → Restart → Gateway Reset → Calibration.
- "Reset" renamed **Clear Log**; separate **Gateway Reset** button added.
- **Restart** button fixed to use `launchctl kickstart -k` (was `systemctl`).
- Thinking entries now resolve in the log when any "system" entry follows them
  (fixes stale "thinking…" counter after gateway errors or cancellation).
- Removed automatic gateway restart on status-token responses — Gateway Reset
  is manual only.
- History fallback sleep increased 0.6 s → 1.2 s for tool-call persistence.
- Dashboard state banner now shows THINKING / SPEAKING / PAUSED states.

### Audio tuning
- `MIC_GAIN` 3.0 → 5.0×
- `MIC_GATE_PEAK` 300 → 20 (ambient noise floor)
- `MIC_GATE_MIN` 300 → 15
- OpenAI VAD `threshold` 0.45 → 0.35 (more sensitive)
- `prefix_padding_ms` 300 → 500 ms (capture speech onset)
- `silence_duration_ms` 1100 → 700 ms (faster end-of-utterance)
- WebRTC noise suppression aggressiveness 1 → 2
- `SPEAK_INTERRUPT_PEAK` floor 300 → 150
- `SPEAK_INTERRUPT_BLOCKS` 6 → 3 (150 ms sustained to interrupt)
- `INTERRUPT_SAFETY` factor 3.0 → 1.8×

---

## [1.0.0] — 2026-05-18

Initial Mac Mini fork of [openclaw-RealTimeTalk](https://github.com/w2ayz/openclaw-RealTimeTalk) (v1.3 Pi).

### Added
- CoreAudio device discovery via `sounddevice.query_devices()` (replaces `pactl`).
- Edge TTS as primary synthesiser, invoking the existing
  `~/.openclaw/workspace/skills/edge-tts/scripts/tts-converter.js`.
- macOS `say` as offline TTS fallback when Edge TTS times out or fails.
- ffmpeg-based audio decoder (`_decode_to_pcm`) — handles both Edge MP3 and
  `say` AIFF output, normalising to 24 kHz mono int16.
- `sounddevice.play()`-based output with speech-interrupt via mic-level polling.
- LaunchAgent template (`ai.openclaw.realtimetalk.plist`) and toggle script
  (`RealTimeTalk-toggle.sh`) wrapping `launchctl bootstrap/bootout/kickstart`.
- `RealTimeTalk-install-mac.sh` installer: brew dependency check, venv setup,
  OpenAI key precondition check, interactive device selection, plist install.
- Bluetooth-mic warning surfaced in dashboard `/device-status` (macOS SCO
  degradation when BT mic+speaker share a device).
- `_mac_notify()` helper for macOS Notification Center pop-ups on wake/sleep.

### Changed
- Removed PipeWire WebRTC AGC virtual source — CoreAudio handles input gain
  at the driver level; software `MIC_GAIN`/`MIC_GATE_PEAK` retained as
  fine-grained control.
- `speak()` rewritten end-to-end: Edge TTS primary, `say` fallback, ffmpeg
  PCM decode, sounddevice playback with interruptible monitoring.
- `run_speaker_calibration()` replaced — same FFT/SNR algorithm but no
  PipeWire sink switching or `paplay` / `aplay` subprocesses.
- Service-file editing helpers (`_update_service_*`) operate on the launchd
  plist (`plistlib`) instead of the systemd unit file.
- `--alsa-output` flag renamed to `--output-device` (accepts CoreAudio device
  index); old flag still accepted for compatibility but ignored.
- `--input-source` flag now logs a warning and is ignored — use `--input-device`.

### Removed
- All `pactl`, `pw-cli`, `paplay`, `aplay` subprocess calls from the daemon's
  audio paths.
- PipeWire WebRTC AGC config file management (`~/.config/pipewire/*.conf`).
- ALSA card-detection helpers (`_alsa_card_info`, `_find_usb_speaker_sink_name`).
- Piper TTS binary dependency (replaced by Edge TTS + `say`).
- systemd service file management (replaced by launchd plist editing).

### Known issues
- Some legacy HTTP routes still reference PipeWire concepts (sink switching,
  AGC source picker) and will log warnings on click. Mac-native equivalents
  for these are TODO; the core daemon flow is unaffected.
- `--data-format=LEI16@24000` flag to `say` was found unsupported on the
  current macOS — `say` now emits its default AIFF format, and ffmpeg decodes
  whatever it produces.
