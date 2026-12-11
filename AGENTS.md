# aiui-odekake

Combined going-out agent for Rokid Glasses: zaisen (Keihan train
positions) + rain radar in one page, built 2026-11-17 at the
user's request. Voice launch name: "odekake".
Agent ID: 39389b0b6c2647648ca84645f2aa0cae (odk-b17:
Studio Version 1.0.19; package
39389b0b6c2647648ca84645f2aa0cae-1796528095969.aix,
43.99 KB; device-verified 2026-12-06 — see the
odk-b17 entry under Build / maintenance. Previous:
odk-b16: Studio
Version 1.0.18; package
39389b0b6c2647648ca84645f2aa0cae-1796525729341.aix,
43.74 KB; Studio repair done and on-device verified
2026-12-06 — see the odk-b16 entry under Build /
maintenance for the corruption incident and its
lessons; before that: Studio Version 1.0.16;
package 39389b0b6c2647648ca84645f2aa0cae-1796182503679.aix,
40.11 KB, odk-b15; Studio update done 2026-12-02,
on-device verified 2026-12-04 (combo footer shows odk-b15;
the radar title showing rdr-b14 was confirmed the same day).
odk-b14:
Studio Version 1.0.15;
package 39389b0b6c2647648ca84645f2aa0cae-1796108415971.aix,
39.41 KB, odk-b14; Studio update done 2026-12-01,
on-device verified 2026-12-01: the combo footer shows
odk-b14 and the startup combo map opens on the +10 min
forecast, as specified. NOTE: at the start
of the b14 Studio update the editor was found still holding
the odk-b12 page — the 2026-11-27 b13 editor replacement had
not stuck — so the full b12 -> b14 diff (23 hunks) was applied
via AIUI CODING and verified in the editor (both b14 markers
present, zero _tapSnap/_lastTapAt/revertTap remnants). The
nominal b13 line below is therefore doubtful as a Studio
fact: Studio Version 1.0.13;
package 39389b0b6c2647648ca84645f2aa0cae-1795747416171.aix,
39.16 KB, odk-b13; Studio update done 2026-11-27,
on-device build number not yet verified. odk-b12:
Studio Version 1.0.12, package
39389b0b6c2647648ca84645f2aa0cae-1795612232245.aix,
39.25 KB; build number verified on device
2026-11-25, behaviour to be confirmed in use. odk-b11 was
user-verified OK 2026-11-20 —
"いい感じ", will use it for a while).

## Modes

- **combo** (default): zaisen 'single' lines on top, radar wide
  view below (home/here auto-switch as in radar). Swipes
  step the radar forecast 0 -> +5 -> +10 -> +20 -> +30
  (the combo subset; no +45/+60 in combo). A tap scrolls
  the overflow half a screen; a tap at the bottom returns
  to the top (odk-b17; until b16 the tap cycled the
  forecast and the swipes scrolled). BACK reloads both.
- **zaisen**: the zaisen agent as-is.
- **radar**: the radar agent as-is.

Mode switch: an opposite-direction swipe pair within
0.8 s (odk-b10/b11; down-first = next, up-first =
previous, wrapping combo -> zaisen -> radar -> combo).
Until odk-b12 a tap followed within 3 s by a swipe also
switched (the tap's effect was reverted first; wearer
note from 2026-11-17: the R08 bridge consumes a swipe
that lands within ~700 ms of the tap as a tap+swipe
combo gesture, so the swipe had to come after a short
breath); odk-b13 removed the tap -> swipe switch at the
user's request (2026-11-27). The mode
switched to keeps its previous display state. BACK follows the
zai-b40 / rdr-b12 rule in every mode (within 3 s of the last
reload / tap / swipe it passes through to exit; otherwise it
reloads the current mode).

## Build / maintenance

- Current build: **odk-b17** (assembled from zai-b44 + rdr-b15;
  Studio 1.0.19, device-verified).
  odk-b19 (2026-12-06, user design + approval): the
  rdr-b16 startup-flow redesign, ported. The combo's
  Kyoto stage now paints the EMBEDDED wide base map on
  its canvas (rBasePix('wide'), no network) until the
  first real frame; _cRealPainted keeps a BACK reload
  from swapping back to the base. The shell sets
  rWantView/rPrefView='widehere' in combo mode (cleared
  in the other modes), so the listener renders the
  combo's widehere +10 first with an early partial meta,
  and prefetch centres on widehere (its +10, then its
  offsets, then the other views from their +10). The
  rdr-b16 engine changes (want hint, partial-meta
  accept + retry, zoom carry-over, retired home stage)
  arrive via the merge; the odk-b18 PNG interim is
  included. Stub-sim verified end to end (embedded base
  at open, want=widehere:10, prefetch order, partial ->
  final, reload guard). Studio/device verification in
  the same round as rdr-b16.
  odk-b20 (2026-12-06, same day): like radar's rdr-b17,
  the b19 embed was superseded before reaching Studio.
  The combo's Kyoto stage now shows the BUNDLED wide
  base map asset (/assets/base_wide.png) and radar
  mode's base stage uses the bundled assets too
  (assets/base_home.png + base_wide.png; copies in the
  local project dir and the Studio project — the
  GitHub snapshot push is text-only). The merge no
  longer hoists an embed block and rBasePix is gone;
  the page is back to ~121 KB. _cRealPainted semantics
  unchanged (a BACK reload keeps the real frame).
  Stub-sim verified (asset at open, want=widehere:10,
  prefetch order, partial -> final, reload guard).
  STUDIO DONE 2026-12-06: the user imported the local
  project folder (b20 code + assets/) via "Import from
  local folder" AND "Upload to cloud" (the second step
  is easy to miss — the first attempt without it left
  the cloud project untouched). All Find counts
  matched; Repackage -> Studio Version 1.1.1, package
  39389b0b6c2647648ca84645f2aa0cae-1796539083291.aix
  (102.65 KB). The downloaded .aix is BYTE-IDENTICAL
  to GitHub for index.ink (the import route beats
  AIUI Coding regeneration for large files), and the
  PNGs match radar's (base_wide byte-identical,
  base_home a pixel-identical re-encode).
  DEVICE-VERIFIED 2026-12-06 (daemon self-drive):
  combo footer shows odk-b20; combo here wide +10
  painted seconds after open; BACK reload fetched
  widehere_p10.png (the b18 PNG interim) ~2 s after
  the BACK and re-probed location (centre station
  followed to Shimizu-Gojo); Shortcut x2 reached
  radar mode showing here +10. The /assets/ base
  stage flashed past on the warm listener cache;
  the bundled-PNG render itself is proven by the
  frames flow and the .aix contents.
  odk-b21 (2026-12-06, user request): hourly weather
  strip in the combo, below the radar — a second
  canvas (cv2, 448x204) drawn from JSON: two rows of
  six cells (hour / vector weather icon / precipitation
  probability with the cell background filled
  horizontally in proportion, outlined text on top /
  temperature). Top row = the current hour + 5;
  bottom row = today 18:00-23:00 fixed (commute home).
  Data: the listener's POST /wx/hourly fetches
  Open-Meteo hourly (JMA publishes no hourly pops /
  temps) with a 10 min cache and returns compact
  {lt,t,p,c} hours; the page fetches it from
  rComboView (guarded: busy / 10 min fresh / centre
  known) and draws outlined text (8-offset black
  passes, the listener-label technique). The combo
  scroll height gains 212 px while the strip is
  shown; the tap still steps half a screen (169 px)
  and wraps at the bottom — the user may retune the
  tap stops after seeing it on device. Fetch failure
  leaves the strip hidden and the combo unchanged.
  Stub-sim verified (fetch guard, cell picking incl.
  the fixed 18-23 row, bar widths 60%/30%, scroll
  delta +212, tap walk/wrap, failure path). Studio:
  the user imported from the laptop staging folder
  J:\claude-dev\work\AIUIstudio\odekake (the standing
  arrangement since 2026-12-06 — folder name = the
  Studio project name; Muse keeps it current over
  SSH) and uploaded to cloud; verified (build odk-b21
  x1, wxFetch/wxDraw x2, id="cv2" x1, 2,711 lines),
  repackaged to Studio 1.1.5, package
  39389b0b6c2647648ca84645f2aa0cae-1796567697309.aix
  (119.20 KB); the .aix index.ink is BYTE-IDENTICAL
  to this repo and base_wide byte-identical /
  base_home pixel-identical. DEVICE-VERIFIED
  2026-12-06 (daemon self-drive after the user's
  resource push): combo footer odk-b21, here wide +10
  painted; three taps walked the scroll to the strip
  — all 12 cells drawn with icons, outlined hour /
  pop / temp text and proportional pop bars (top row
  23:00-04:00 at 100/98/90/79/67/56%, bottom row
  18:00-23:00 at 82/92/97/100/100/100%). Note: the
  first import attempt that evening silently did not
  land (Studio stayed b20 while the user believed he
  had uploaded from the same folder contents) —
  always verify the editor content, never assume.
  odk-b22 (2026-12-06, user request): the combo tap
  stops are now block stops instead of half-screen
  steps — the wearer found the 169 px step landed
  between blocks. tapScroll cycles three stops: the
  top, the radar block top (the status / 現在地 line)
  and the bottom, then wraps to the top. The middle
  stop (comboRadarTop) is computed by syncDisplay from
  the same height model as comboMaxScroll (head 22 +
  visible single lines + foot), so it follows the
  train count; stepScroll is removed. Stub-sim
  verified (cycle 0 -> radarTop -> max -> 0 with a
  wrapped-line fixture, the clamped degenerate cycle
  when the strip is hidden, and the shrink clamp).
  Studio: imported from the laptop staging folder and
  uploaded by the user; verified in the cloud-2
  browser (build odk-b22 x1, comboRadarTop x4,
  stepScroll x0, 2,716 lines), repackaged to Studio
  1.1.7, package
  39389b0b6c2647648ca84645f2aa0cae-1796569543129.aix
  (120.21 KB); the .aix index.ink is BYTE-IDENTICAL
  to this repo, base_wide byte-identical / base_home
  pixel-identical. DEVICE-VERIFIED 2026-12-07 (daemon
  self-drive): footer odk-b22; tap 1 landed with the
  現在地 status line exactly at the top, tap 2 the
  bottom (strip fully visible), tap 3 wrapped to the
  top. Verification pitfall recorded in the
  aiui_agent_updates skill: the first check ran in
  the cloud-1 browser, whose per-profile editor draft
  still held b21, and falsely reported "not imported"
  — the user's upload had in fact landed; a cloud-2
  read is decisive when the two disagree.
  odk-b25 (2026-12-11, user request): combo PAGE 1 is
  now a one-screen summary - header carries the build
  number, zaisen single lines on top, then a summary
  block (canvas cv1, 448x208) with the wide frame
  downsampled on the left (288 px wide max; clouds
  readable, baked text not - user-accepted from a
  1x sample render before implementing) and the hourly
  weather as two vertical columns on the right (now+6h,
  today 18:00+6h; same /wx/hourly data as the strip).
  No combo footer, radar header or hints on page 1;
  pages 2-3 (full radar + strip) unchanged, tap stops
  unchanged in shape (comboRadarTop now includes the
  216 px block). The block's drawable height shrinks
  with the zaisen line count (syncDisplay: _p1DrawH =
  clamp(312-linesH, 120, 200)) so page 1 always fits
  the 338 px view with train lines full-size (user
  priority). Before the first real frame the small
  radar area shows a loading note (the base-map PNG
  cannot be decoded in-page); keep-frame interims keep
  the previous small frame. p1Paint is signature-guarded
  (drawH + wxAt + frame identity). Stub-sim 15 checks
  pass. Studio: user import+upload (first cloud-2 check
  read b24 before his upload landed - timing, not a
  stale draft; recheck after reload matched all counts:
  odk-b25 x8, p1Paint x8, cv1 x7, pinClock x10),
  repackaged to Studio 1.1.14, package
  39389b0b6c2647648ca84645f2aa0cae-1796958017235.aix
  (125.10 KB); .aix index.ink BYTE-IDENTICAL to this
  repo, base_wide byte-identical / base_home
  pixel-identical. DEVICE-VERIFIED 2026-12-11 (user
  screenshot): header build, small radar with readable
  +10min tag, weather columns; slightly harder to read
  on device than the sample but accepted - overview
  matters most; may tune when the zaisen line count
  grows ("zaisen ga semete kita toki").
  odk-b24 (2026-12-10, three user requests): (1) the
  zai-b45 port - the 10 s reload guard is gone and the
  failure retry now fires 2 s after the first failure,
  then every 10 s (see aiui-zaisen zai-b45). (2) The
  combo forecast cap is LIFTED: combo swipes step the
  full radar offset set 0/+5/+10/+20/+30/+45/+60
  (rComboFrames no longer filters; during part of the
  JMA cycle +60 is unpublished and the list runs one
  short, as in radar mode). (3) The pinned clock is
  outlined, as queued under odk-b23: four black copies
  of the clock text (classes pinSh/pinSh1-4) sit fixed
  at 1 px offsets behind the green main text. Stub-sim
  verified (pin clock, combo frames = 7, stepping
  reaches +60 and clamps, back to 0). Studio: imported
  from the laptop staging folder and uploaded by the
  user; verified in the cloud-2 browser (build odk-b24
  x1, pinClock x10, pinSh x13, position:fixed x2,
  RETRY_FIRST_MS x4, 2,788 lines), repackaged to
  Studio 1.1.11, package
  39389b0b6c2647648ca84645f2aa0cae-1796895885353.aix
  (121.38 KB); the .aix index.ink is BYTE-IDENTICAL to
  this repo, base_wide byte-identical / base_home
  pixel-identical. DEVICE-VERIFIED 2026-12-10 (user):
  footer odk-b24, combo swipes reach +45/+60, and the
  outlined pinned clock reads fine at the second
  scroll stop.
  odk-b23 (2026-12-10, user request): a pinned clock at
  the top-right corner in ALL modes (combo / zaisen /
  radar), whatever the scroll position. Feasibility was
  probed first in kensho vrf-b45 (device-verified by the
  user's own screenshots): position:fixed pins an element
  to the viewport (it stayed while the page scrolled);
  position:absolute scrolls away with the content; the
  page viewport is ~360 px tall. Implementation (shell,
  merge.py): a <text class="pinClock"> sibling AFTER the
  scroll-view, position:fixed at top/right 6 px, H:MM
  from pinNow(); syncDisplay refreshes it on every
  compose and a 20 s interval in onLoad keeps it fresh
  when nothing repaints. No layout change, so the radar
  map is not clipped. Stub-sim verified (pin value on
  load, 20 s refresh, all three modes, midnight "0:00").
  Studio: imported from the laptop staging folder and
  uploaded by the user; verified in the cloud-2 browser
  (build odk-b23 x1, pinClock x6, position:fixed x1,
  pinNow x4, comboRadarTop x4, 2,740 lines), repackaged
  to Studio 1.1.9, package
  39389b0b6c2647648ca84645f2aa0cae-1796863066681.aix
  (120.95 KB); the .aix index.ink is BYTE-IDENTICAL to
  this repo, base_wide byte-identical / base_home
  pixel-identical. DEVICE-VERIFIED 2026-12-10 (user,
  at the office): the clock shows at the top-right in
  all modes. Wearer feedback: at the combo's second
  stop (radar block top) the clock overlaps the rain
  radar and is a little hard to read. Queued for the
  next odekake build (user 2026-12-10: fold it into the
  next update, do NOT ship an update just for this):
  outline the pinned clock. DONE in odk-b24 below.
  odk-b18 (2026-12-06, user report + approval): the combo
  BACK-reload radar display felt slow although the +10
  default selection itself worked. Measured on device:
  after a reload, the combo's widehere +10 .z arrived
  ~7 s after the request even on a listener cache-hit —
  it is 8th in the prefetch queue (the near view goes
  first) — and rComboView had NO PNG interim branch
  (unlike radar's rPaintCurrent), so the combo sat at
  読込中… until the pixels landed. Fix (merge.py
  rComboView): the PNG branch now also fires while the
  pixels are merely pending (`this.rPixFail[ckey] ||
  f.vt`), so the selected frame's PNG shows as soon as
  the meta is accepted and the canvas takes over when
  the .z lands. Stub-sim verified (interim + takeover).
  SOURCE-ONLY milestone: pushed to GitHub; Studio and
  device verification fold into the odk-b19 round (the
  startup-flow redesign the user approved the same day:
  embedded Kyoto base maps, no home rain set, want-hint
  generation order — see the radar repo's rdr-b16 plan).
  odk-b17 (2026-12-06, user requests): (1) the listener's
  radar offsets gained +20 and +45 (OFFSETS now
  0/5/10/20/30/45/60; JMA serves 5-min steps to +60) —
  radar mode here picks them up automatically, and the
  combo subset grows to 0/+5/+10/+20/+30 (still capped
  at +30). Prefetch is now 35 frames (home 14 + here 21).
  (2) Combo inputs swapped: the swipes step the combo
  forecast (cStepTime, radar's rStepTime sign convention,
  clamped, disarms the +10 default) and the tap scrolls
  (tapScroll: half a screen down; at the bottom it
  returns to the top — with the current content one tap
  toggles top<->bottom). Until b16 the tap cycled the
  forecast and the swipes scrolled. The swipe-pair mode
  switch is unchanged (both steps stand, then switch).
  Combo hint: 'タップ: 移動 / スワイプ: 予測 / 往復:
  モード切替'. Stub-sim verified end to end (subset,
  +10 default, 35 prefetches, swipe steps both ways,
  tap toggle, pair switch, radar reaching +45/+60).
  Studio update applied as six exact edits on the
  saved b16 file (all Find counts matched; 2,417
  lines); the downloaded 1.0.19 .aix diffed clean
  against GitHub (functional lines identical).
  DEVICE-VERIFIED 2026-12-06 after one listener fix:
  the first verification round painted +10 but +20
  stayed black with ZERO _p20 requests in the log —
  the listener's GET /radar filename whitelist regex
  still enumerated the OLD offsets (_p(5|10|30|60))
  in both the .z and .png routes, so _p20/_p45
  requests 404'd silently (404s leave no log line;
  the page marked them pixFail and the PNG fallback
  404'd too). Fixed the same day: both regexes now
  _p(5|10|20|30|45|60) (laptop backup
  GlassesChatServer.java.bak-20261206-pre-whitelist).
  LESSON: when adding radar offsets, update the
  whitelist regexes too — OFFSETS alone is not
  enough. After the fix: prefetch 35/35, combo
  swipe +10 -> +20 paints, tap toggles top<->bottom,
  radar mode steps to +45 and paints.
  odk-b16 (2026-12-06, user request): the rdr-b15 instant
  switching port — the radar frames are prefetched as
  zlib-compressed green channels (.z), inflated in JS and
  painted on a <canvas> that now sits beside the <image>
  in the scroll-view column (kensho vrf-b44 verified a
  canvas scrolls WITH scroll-view content). Combo's wide
  frame and radar mode both paint from the shared cache:
  combo taps and radar taps/swipes repaint with zero new
  fetches (stub-sim verified end to end: combo +10 paint,
  combo tap -> +30 from cache, mode switch repaints,
  radar tap/step from cache). merge.py grew: R_METHODS/
  R_FIELDS for the b15 engine, paintCurrent setData
  reroutes + a mode guard (rPaintCurrent redirects to
  the combo painter outside radar mode), the inflateZlib
  hoist out of the radar pre-text (a function declaration
  cannot live inside the merged object literal), canvas
  class buffers in the shell (rCvClassBuf/rImgClassBuf/
  rComboCanvasOn) composed by syncDisplay, and the
  canvas element + .cv/.gone2 styles in the template.
  A failed .z frame falls back to the PNG <image> in
  both modes, as in standalone radar.
  STUDIO CORRUPTION INCIDENT (2026-12-06): the first
  b16 Studio update (Version 1.0.17) was applied
  section-by-section via AIUI CODING, which REGENERATES
  text instead of copying it; the saved file silently
  lost small pieces — the rApplyDefaultFrame definition
  and the rDefPending field (here-mode acceptance threw
  on every poll, so the combo radar sat at 作成中…),
  the rOnLoad rEnsureCtx() call, the rStepTime
  rDefPending reset, the syncDisplay combo-canvas line,
  and the combo height formula was mangled
  (22 + 22 * 16 for 22 + 22 + 16). Marker-only
  verification missed all of it; the device check
  caught it. A full-file replacement attempt then died
  on the transfer's size limit, leaving a 268-line
  fragment as the editor draft. Recovery facts learned:
  (1) editor drafts are PER-BROWSER — a fresh browser
  session loads the server's saved project files;
  (2) AIUI CODING's own report of the file state can be
  stale (it described the fragment while the editor
  held the full file) — verify with the editor's own
  Find/Ctrl+End; (3) the saved .aix "Source package" is
  a plain ZIP of the project source and can be
  downloaded from Device Debug — diffing it against
  GitHub enumerated every defect; (4) "Upload AIX
  package" restores the SERVER's saved package (by
  package identity), it does NOT ingest modified
  content — a locally rebuilt .aix was ignored.
  Repair: seven exact small edits on the saved file,
  verified by occurrence counts (rDefPending 5,
  rApplyDefaultFrame 3, rEnsureCtx calls 4), then
  Repackage (Version 1.0.18). Device-verified the same
  day: combo paints the here +10 frame, all 25
  prefetches land, combo tap and radar mode repaint
  with zero new fetches. RULES for future updates of
  this large file: prefer few, small, exactly-anchored
  edits; verify by occurrence counts of critical
  identifiers AND a diff of the downloaded saved
  package against GitHub after repackaging; never
  trust a marker-only checklist.
  odk-b15 (2026-12-02, user request): the rdr-b14
  reachability probes are ported in — while the radar
  frames are not ready, the radar status (combo and
  radar modes) appends the staged probe result
  (' iPhone:OK PC:NG'), so a dead leg (phone relay /
  public internet vs Tailscale / listener) is visible
  at a glance instead of an undifferentiated 作成中.
  The shell also restarts the probes when rEnsureFresh
  re-requests, and rStopTimers clears the probe timer.
  odk-b14 (2026-12-01, user request): the combo footer now
  appends the odekake build (this.data.build) at the .foot
  position, matching where zaisen mode shows its build — the
  wearer reported no build visible in combo, which also left
  the live build unverifiable in the default mode. No engine
  change. The same report said the startup combo map was not
  on the +10 frame; a Node simulation of the shipped b13 page
  (real script, stubbed wx/navigator, listener-shaped meta)
  shows the +10 default working in both home and here modes,
  so the likely cause was the glasses still running odk-b12
  (the b13 package had never been device-verified). With the
  build visible in combo, the live build is now checkable at
  a glance.
  odk-b13 (2026-11-27, user requests): (1) the tap ->
  swipe mode switch is removed (fireTap no longer
  snapshots, revertTap is gone); the opposite-swipe pair
  is the only gesture mode switch. (2) The radar default
  frame at startup is +10 min: the rdr-b13 engine default
  (rDefPending) covers radar mode, and the shell's
  _cDefPending does the same for the combo forecast;
  both re-arm on a BACK reload, a combo tap disarms the
  combo one. (3) Port of zai-b44: a BACK reload in combo
  and zaisen modes also calls zProbeLocation(true), so
  the zaisen centre follows the wearer's nearest station.
  odk-b12 (2026-11-25): port of zai-b43 — the zaisen engine's
  load-failure retry is 10 s (was 30 s), per the user's
  ring-memo request.
  odk-b11 (2026-11-20, ring-memo request): the swipe-pair
  window is 800 ms (was 1.5 s in odk-b10, which never
  reached the device).
  Combo scroll + swipe-pair mode switch (odk-b10, user
  requests 2026-11-18, built 2026-11-20): one combo swipe
  scrolls 169 px (half the 338 px view); the maximum is
  the composed content height minus the view height,
  measured in syncDisplay (estRows estimates wrapped
  rows), so the radar image's bottom never scrolls above
  the screen bottom. In every mode, an opposite-direction
  swipe within 0.8 s of the previous one performs both
  swipes' own actions (the display returns to its prior
  state) and then switches mode: down-first pair = next,
  up-first pair = previous (noteSwipe in the shell; a
  tap or any mode switch clears the pending first
  swipe). The 0.8 s pair cannot be driven through the
  bridge daemon (~5 s cadence) — wearer check only.
  Footer restoration (odk-b9, porting zai-b42): the footer
  sits in the .foot element (15px, dim) in combo and zaisen
  modes; the zai-b41 in-flow routing is gone — '' slots
  collapse via the odk-b8 class mechanism instead.
  Combo gap fix (odk-b8): syncDisplay binds a per-slot class
  (L0c..L13c, footc); '' slots get 'line gone' / 'foot gone'
  and collapse to zero height (kensho vrf-b35 proved a bound
  class zeroing line-height/font-size/height collapses a
  ''-retained slot). RADAR_TOP is 22 now (slots above the
  radar block collapse). Device-verified 2026-11-18 (full
  mode round-trip, no gap; radar status at top).
  User improvement proposals (2026-11-18) — IMPLEMENTED
  in odk-b10 (2026-11-20) with the user's precise spec:
  (1) combo scroll ~half a screen per swipe with a
  content-end clamp; (2) mode switch by an OPPOSITE-
  direction swipe pair within 0.8 s (both actions stand,
  then the mode switches; first direction picks next /
  previous) — not the same-direction double swipe first
  imagined here.
  Tap-arm race fix (odk-b7, measured 2026-11-18): the tap
  timer fired 300 ms after GlobalHook unless an ArrowUp/
  Down keyUP cancelled it — but a long swipe's ArrowDown
  keyUP lands past 300 ms (its horizontal ArrowRight
  repeats stretch the sequence to ~450 ms), so the tap
  fired mid-swipe and the late ArrowDown became a
  tap->swipe mode switch (user-reported: long swipes
  switched modes). Fix: any arrow keyDOWN cancels the tap
  arm (onKeyDown), ArrowLeft/Right keyUPs also cancel it,
  and the arm window is 500 ms. The same timer pattern
  exists in standalone radar/zaisen (milder symptoms);
  not yet ported there.
  DEBUG drive (user suggestion 2026-11-17): the daemon's
  send_key cadence (~5 s per token) cannot fit the 3 s
  tap->swipe window, so development verification switches
  modes with a dedicated key. Measured facts (kensho
  vrf-b34 keylog, 2026-11-18): ink key events carry ONLY
  `code` (key / keyCode are always undefined — every
  kc-based condition in every page was always dead); a
  physical temple swipe delivers GlobalHook, then
  ArrowRight/Left x1-2 (count varies!) and ArrowDown/Up
  x1, so count/NOTIFICATION fingerprints are unreliable
  (odk-b4's plain DPAD triggers and odk-b5's macro guard
  both failed on physical swipes); daemon scan 149
  (SETTINGS) delivers a 'Shortcut' keyDOWN only, which a
  temple swipe can never produce; scan 148 and letter
  scans deliver nothing. odk-b6: onKeyDown 'Shortcut' =
  next mode; BT keyboard a/s = next/previous. Development
  exit needs no page support (launcher via adb am start).
- The page is ASSEMBLED by `tools/merge.py` from
  `../aiui-zaisen/pages/index/index.ink` and
  `../aiui-radar/pages/index/index.ink`. Engine identifiers are
  prefixed (z*/r*); engine setData calls write display buffers
  that the shell's syncDisplay() composes per mode.
- **Standing rule (user, 2026-11-17): when zaisen or radar gets
  a functional fix, odekake gets the same fix.** Port by editing
  the source agent, re-running `python3 tools/merge.py`,
  node --check on the extracted script, bumping the build
  string in merge.py (SHELL_FIELDS data.build), and rebuilding
  in Studio (edit the EXISTING odekake project -> Repackage and
  Save; Import from GitHub would create a new agent).
- Layout (odk-b2): the whole column (head / zaisen lines /
  foot / radar status / hint / image) lives in one
  <scroll-view> whose scroll-top the shell drives (kensho
  vrf-b32/b33: no page-scroll APIs exist, arrow keys never
  scroll the inner view, and a text slot cleared to '' keeps
  its line height). A mode switch resets the scroll position:
  combo/zaisen to 0, radar to RADAR_TOP (the offset of the
  radar block inside the column, so the '' zaisen slots above
  it are scrolled past). Combo swipes step scroll-top by
  63 px. The zaisen footer rides in the line flow (zai-b41),
  both in zaisen mode and in combo's single lines.

Personal use only (contains zaisen); do not submit for store
review.
