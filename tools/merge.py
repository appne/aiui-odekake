#!/usr/bin/env python3
"""Assemble the odekake AIUI page from the zaisen (zai-b44) and
radar (rdr-b14) pages.

Odekake is a combined agent: it embeds both engines in one page
and switches between combo / zaisen / radar display modes. The
engines are merged mechanically so that a fix in aiui-zaisen or
aiui-radar can be ported by re-running this script:

  1. zaisen identifiers are prefixed z*, radar identifiers r*
     (word-boundary renames; the timetable storage key and URLs
     are untouched).
  2. Each engine's setData() calls are rerouted to engine-local
     display buffers; the shell's syncDisplay() composes the
     visible fields for the current odekake mode.
  3. The engines' own onKeyUp / data blocks are dropped; the
     shell owns data, key handling and the mode-switch gesture.

After a re-merge, eyeball the diff, node --check the script,
bump the build string in SHELL_FIELDS (data.build), and rebuild
in Studio as usual.
"""
import re
import sys

BASE = '/home/hatch/workspace/rokid-ios-bridge/'
Z_IN = BASE + 'aiui-zaisen/pages/index/index.ink'
R_IN = BASE + 'aiui-radar/pages/index/index.ink'
OUT = BASE + 'aiui-odekake/pages/index/index.ink'


def script_body(path):
    text = open(path, encoding='utf-8').read()
    m = re.search(r'<script setup>\n(.*)\n</script>', text, re.S)
    if not m:
        sys.exit('no script setup in ' + path)
    return m.group(1)


def rename(text, pairs):
    for old, new in pairs:
        text = re.sub(r'\b' + re.escape(old) + r'\b', new, text)
    return text


def must_replace(text, old, new, count=1):
    if old not in text:
        sys.exit('MISSING replacement target:\n' + old[:200])
    return text.replace(old, new, count)


# ---------------------------------------------------------------- zaisen
Z_METHODS = [
    ('fetchTimetableRemote', 'zFetchTimetableRemote'),
    ('fetchTimetable', 'zFetchTimetable'),
    ('isCountdownOvertake', 'zIsCountdownOvertake'),
    ('isOvertakeWait', 'zIsOvertakeWait'),
    ('isNakanoshima', 'zIsNakanoshima'),
    ('noteFetchFailure', 'zNoteFetchFailure'),
    ('startAutoReload', 'zStartAutoReload'),
    ('stopAutoReload', 'zStopAutoReload'),
    ('nearestStation', 'zNearestStation'),
    ('parsedTrains', 'zParsedTrains'),
    ('probeLocation', 'zProbeLocation'),
    ('saveTimetable', 'zSaveTimetable'),
    ('serviceDateStr', 'zServiceDateStr'),
    ('nextTrainsText', 'zNextTrainsText'),
    ('notPassedFocus', 'zNotPassedFocus'),
    ('updateTypeWarn', 'zUpdateTypeWarn'),
    ('resolveType', 'zResolveType'),
    ('scheduleRetry', 'zScheduleRetry'),
    ('onReloadTick', 'zOnReloadTick'),
    ('fetchData', 'zFetchData'),
    ('parseTrain', 'zParseTrain'),
    ('trainLabel', 'zTrainLabel'),
    ('stationLine', 'zStationLine'),
    ('applyLines', 'zApplyLines'),
    ('renderSingle', 'zRenderSingle'),
    ('typeKeyFor', 'zTypeKeyFor'),
    ('ttDayType', 'zTtDayType'),
    ('nowMinutes', 'zNowMinutes'),
    ('lastDestOf', 'zLastDestOf'),
    ('autoActive', 'zAutoActive'),
    ('applyHead', 'zApplyHead'),
    ('clockText', 'zClockStr'),
    ('clearRetry', 'zClearRetry'),
    ('stopsAt', 'zStopsAt'),
    ('failHead', 'zFailHead'),
    ('onLoad', 'zOnLoad'),
    ('onUnload', 'zOnUnload'),
    ('render', 'zRender'),
    ('move', 'zMove'),
]
Z_FIELDS = [
    ('_ttLastTry', 'zTtLastTry'),
    ('_reloadUntil', 'zReloadUntil'),
    ('_reloadTimer', 'zReloadTimer'),
    ('_lastFetch', 'zLastFetch'),
    ('_headBase', 'zHeadBase'),
    ('_retryTimer', 'zRetryTimer'),
    ('_clockTimer', 'zClockTimer'),
    ('_posByWdf', 'zPosByWdf'),
    ('_lastOkHm', 'zLastOkHm'),
    ('_elapsedSec', 'zElapsedSec'),
    ('_userMoved', 'zUserMoved'),
    ('_trains', 'zTrains'),
    ('_posDate', 'zPosDate'),
    ('_posAt', 'zPosAt'),
    ('_delay', 'zDelay'),
    ('_nowMin', 'zNowMin'),
    ('_typeWarn', 'zTypeWarn'),
    ('_typeCov', 'zTypeCov'),
    ('_mode', 'zMode'),
    ('_tt', 'zTt'),
]

z = script_body(Z_IN)
z_consts, z_obj = z.split('export default {', 1)
# Drop the data block (the shell owns data) and the engine's own
# onKeyUp (the shell owns keys); keep everything else verbatim.
z_obj = re.sub(r'  data: \{.*?\n  \},\n(?=  _trains:)', '', z_obj, flags=re.S)
z_obj = z_obj[:z_obj.index('\n  onKeyUp(event) {')]
z_consts = rename(z_consts, Z_METHODS + Z_FIELDS)
z_obj = rename(z_obj, Z_METHODS + Z_FIELDS)
z_obj = z_obj.replace('this.data.center', 'this.zCenter')
# setData reroutes -> display buffers + syncDisplay.
z_obj = must_replace(z_obj,
    "    this.setData({ head: mark + this.zHeadBase + modeMark + (this.zTypeWarn ? ' ⚠種別表' : ''), clock: this.zClockStr() });",
    "    this.zHeadText = mark + this.zHeadBase + modeMark + (this.zTypeWarn ? ' ⚠種別表' : '');\n"
    "    this.zClockText = this.zClockStr();\n"
    "    this.syncDisplay();")
z_obj = re.sub(r"this\.setData\(\{ foot: (.+?) \}\);",
               r"this.zFootText = \1; this.syncDisplay();", z_obj)
z_obj = must_replace(z_obj, "        this.setData({ center: idx });",
                     "        this.zCenter = idx;")
z_obj = must_replace(z_obj, "    this.setData({ center: c });",
                     "    this.zCenter = c;")
z_obj = must_replace(z_obj,
    "    const patch = {};\n"
    "    for (let k = 0; k < 14; k++) patch['L' + k] = lines[start + k] || '';\n"
    "    // (zai-b42) The footer lives in its own .foot element\n"
    "    // (15px, dim) at all times again. The zai-b41 in-flow\n"
    "    // workaround is retired: '' slots now collapse through\n"
    "    // the bound 'gone' class (kensho vrf-b35 proved a bound\n"
    "    // class zeroing line-height/font-size/height collapses\n"
    "    // a ''-retained slot), so cleared slots no longer hold\n"
    "    // the footer down on short displays.\n"
    "    for (let k = 0; k < 14; k++) patch['L' + k + 'c'] = patch['L' + k] ? 'line' : 'line gone';\n"
    "    patch.footLine = this.data.clock + ' ' + this.data.foot + ' ' + this.data.build;\n"
    "    this.setData(patch);",
    "    this.zLines = [];\n"
    "    for (let k = 0; k < 14; k++) this.zLines.push(lines[start + k] || '');\n"
    "    this.zFootLine = this.zClockText + ' ' + this.zFootText + ' ' + this.data.build;\n"
    "    this.syncDisplay();")
# renderSingle returns its lines so the combo display can use the
# raw (unwindowed) single-mode lines regardless of the zaisen mode.
z_obj = must_replace(z_obj,
    "    if (upT) {\n"
    "      if (upT.seg !== f) lines.push(this.zStationLine(upT.seg, true));\n"
    "      lines.push('　' + this.zTrainLabel(upT, all, false));\n"
    "    }\n"
    "    this.zApplyLines(lines, centerLine);",
    "    if (upT) {\n"
    "      if (upT.seg !== f) lines.push(this.zStationLine(upT.seg, true));\n"
    "      lines.push('　' + this.zTrainLabel(upT, all, false));\n"
    "    }\n"
    "    return { lines: lines, centerLine: centerLine };")
z_obj = must_replace(z_obj,
    "    if (this.zMode === 'single') { this.zRenderSingle(all); return; }",
    "    if (this.zMode === 'single') { const rs = this.zRenderSingle(all); this.zApplyLines(rs.lines, rs.centerLine); return; }")
# The shell owns the gesture stamps; drop the engines' copies.
z_obj = z_obj.replace("  _lastBackAt: 0,\n", "")
z_obj = z_obj.replace("  _lastInteractAt: 0,\n", "")
z_members = z_obj.rstrip()
assert z_members.endswith(','), 'zaisen members should end with a comma'

# ---------------------------------------------------------------- radar
R_METHODS = [
    ('startProbes', 'rStartProbes'),
    ('runProbes', 'rRunProbes'),
    ('probeText', 'rProbeText'),
    ('refreshWait', 'rRefreshWait'),
    ('pollHereBase', 'rPollHereBase'),
    ('startHere', 'rStartHere'),
    ('hereFailed', 'rHereFailed'),
    ('wantHint', 'rWantHint'),
    ('pollHere', 'rPollHere'),
    ('applyDefaultFrame', 'rApplyDefaultFrame'),
    ('ensureCtx', 'rEnsureCtx'),
    ('frameBase', 'rFrameBase'),
    ('keyOf', 'rKeyOf'),
    ('kickPrefetch', 'rKickPrefetch'),
    ('pumpQueue', 'rPumpQueue'),
    ('expandFrame', 'rExpandFrame'),
    ('paintCurrent', 'rPaintCurrent'),
    ('applyView', 'rApplyView'),
    ('cycleView', 'rCycleView'),
    ('stepTime', 'rStepTime'),
    ('reload', 'rReload'),
    ('onLoad', 'rOnLoad'),
]
R_FIELDS = [
    ('_probeTimer', 'rProbeTimer'),
    ('_probeStopAt', 'rProbeStopAt'),
    ('_probeShown', 'rProbeShown'),
    ('_probePub', 'rProbePub'),
    ('_probePc', 'rProbePc'),
    ('_ctx', 'rCtx'),
    ('_framesByMode', 'rFramesByMode'),
    ('_pixFail', 'rPixFail'),
    ('_pixVt', 'rPixVt'),
    ('_pix', 'rPix'),
    ('_fetchQ', 'rFetchQ'),
    ('_fetchBusy', 'rFetchBusy'),
    ('_painted', 'rPainted'),
    ('_curKey', 'rCurKey'),
    ('_hereBaseReady', 'rHereBaseReady'),
    ('_herePartial', 'rHerePartial'),
    ('_wantView', 'rWantView'),
    ('_prefView', 'rPrefView'),
    ('_lastFrameSrc', 'rLastFrameSrc'),
    ('_homeTimer', 'rHomeTimer'),
    ('_pollTimer', 'rPollTimer'),
    ('_baseTimer', 'rBaseTimer'),
    ('_pollLeft', 'rPollLeft'),
    ('_baseLeft', 'rBaseLeft'),
    ('_hereReqAt', 'rHereReqAt'),
    ('_hereLat', 'rHereLat'),
    ('_hereLon', 'rHereLon'),
    ('_openAt', 'rOpenAt'),
    ('_paintedVt', 'rPaintedVt'),
    ('_homeReady', 'rHomeReady'),
    ('_hereReady', 'rHereReady'),
    ('_basesAt', 'rBasesAt'),
    ('_frames', 'rFrames'),
    ('_fIdx', 'rFIdx'),
    ('_defPending', 'rDefPending'),
    ('_view', 'rView'),
    ('_modes', 'rModes'),
    ('_mode', 'rMode'),
    ('_base', 'rBase'),
    ('_token', 'rToken'),
    ('pollMs', 'rPollMs'),
]

r = script_body(R_IN)
r_pre, r_obj = r.split('export default {', 1)
r_obj = re.sub(r'  data: \{.*?\n  \},\n(?=  _base:)', '', r_obj, flags=re.S)
# Truncate at fireTap: it and onKeyUp belong to the shell.
r_obj = r_obj[:r_obj.index('\n  fireTap() {')]
r_obj = rename(r_obj, R_METHODS + R_FIELDS)
# setData reroutes -> display buffers + rChanged.
r_obj = re.sub(r"this\.setData\(\{ hint: (.+?) \}\);",
               r"this.rHintText = \1; this.rChanged();", r_obj)
r_obj = must_replace(r_obj,
    "    this.setData({ status: '再読込中…', hint: 'もう一度バック: 終了' });",
    "    this.rStatusText = '再読込中…'; this.rHintText = 'もう一度バック: 終了'; this.rChanged();")
r_obj = must_replace(r_obj,
    "        this.setData({ status: v.label + '（更新中…）' + this.rProbeText() });",
    "        this.rStatusText = v.label + '（更新中…）' + this.rProbeText();\n        this.rChanged();")
r_obj = must_replace(r_obj,
    "      this.setData({\n"
    "        imgSrc: this.rBase + 'base_' + v.key + '.png' + bust,\n"
    "        status: v.label + ' の地図（作成中…）' + this.rProbeText()\n"
    "      });",
    "      this.rImgSrc = this.rBase + 'base_' + v.key + '.png' + bust;\n"
    "      this.rStatusText = v.label + ' の地図（作成中…）' + this.rProbeText();\n"
    "      this.rChanged();")
# rdr-b15 (odk-b16): paintCurrent reroutes. The canvas is
# shared between combo and radar modes, so rPaintCurrent
# first redirects to the combo painter when odekake is not
# in radar mode; its setData calls become buffer writes
# (the shell's syncDisplay owns the class bindings).
r_obj = must_replace(r_obj,
    "  rPaintCurrent() {\n"
    "    const views = this.rModes[this.rMode].views;",
    "  rPaintCurrent() {\n"
    "    if (this._oMode !== 'radar') { if (this._oMode === 'combo') { this.rComboView(); this.syncDisplay(); } return; }\n"
    "    const views = this.rModes[this.rMode].views;")
r_obj = must_replace(r_obj,
    "        if (this.data.cvClass !== 'cv') this.setData({ cvClass: 'cv', imgClass: 'radar gone2' });",
    "        this.rCvClassBuf = 'cv'; this.rImgClassBuf = 'radar gone2';")
r_obj = must_replace(r_obj,
    "      if (this.data.cvClass !== 'cv gone2') this.setData({ cvClass: 'cv gone2', imgClass: 'radar' });\n"
    "      this.setData({ imgSrc: src, status });",
    "      this.rCvClassBuf = 'cv gone2'; this.rImgClassBuf = 'radar';\n"
    "      this.rImgSrc = src; this.rStatusText = status; this.rChanged();")
r_obj = must_replace(r_obj,
    "      this.setData({ status: v.label + '（読込中…）' });",
    "      this.rStatusText = v.label + '（読込中…）'; this.rChanged();")
assert "this.setData({ status });" in r_obj, 'paintCurrent status setData missing'
r_obj = r_obj.replace("this.setData({ status });",
                      "this.rStatusText = status; this.rChanged();")
r_obj = must_replace(r_obj,
    "    this.setData({\n"
    "      imgSrc: this.rBase + 'base_' + v.key + '.png' + bust,\n"
    "      status: v.label + ' の地図（作成中…）' + this.rProbeText()\n"
    "    });",
    "    this.rImgSrc = this.rBase + 'base_' + v.key + '.png' + bust;\n"
    "    this.rStatusText = v.label + ' の地図（作成中…）' + this.rProbeText();\n"
    "    this.rChanged();")
r_obj = must_replace(r_obj,
    "    if (this._tapTimer) { clearTimeout(this._tapTimer); this._tapTimer = null; }",
    "    this.clearTapArm();")
# Track the last radar request time for the mode-entry refresh,
# and keep the radar view when a here re-request lands again.
r_obj = r_obj.replace(
    "    this.rOpenAt = Math.floor(Date.now() / 1000);",
    "    this.rOpenAt = Math.floor(Date.now() / 1000);\n    this.rLastReqAtS = this.rOpenAt;")
r_obj = r_obj.replace(
    "            this.rMode = 'here';\n            this.rView = 0;",
    "            const wasHere = this.rMode === 'here';\n"
    "            this.rMode = 'here';\n"
    "            if (!wasHere) this.rView = 0;")
# The comment block above fireTap trails stepTime; trim back to
# the last member's closing comma.
_rlines = r_obj.rstrip().split('\n')
while _rlines and not _rlines[-1].rstrip().endswith(','):
    _rlines.pop()
r_members = '\n'.join(_rlines)
assert r_members.endswith(','), 'radar members should end with a comma'
for _f in ("  _tapTimer: null,\n", "  _tapLockUntil: 0,\n",
           "  _lastReloadAt: 0,\n", "  _lastInteractAt: 0,\n"):
    assert _f in r_members, 'radar field initializer missing: ' + _f
    r_members = r_members.replace(_f, "")
r_comment = r_pre.rstrip()
# rdr-b15 (odk-b16): the radar pre-text now carries a real
# top-level function (inflateZlib) between its comment
# blocks. A function declaration cannot live inside the
# merged object literal, so hoist it out of r_comment and
# emit it beside z_consts, before export default.
_m = re.search(r'function inflateZlib\(u8, expectedLen\) \{.*?\n\}\n', r_comment, re.S)
assert _m, 'inflateZlib not found in radar pre-text'
r_inflate = _m.group(0)
r_comment = r_comment.replace(r_inflate, '')

print('zaisen members:', len(z_members), 'chars; radar members:', len(r_members))

# ---------------------------------------------------------------- shell
HEADER = """// odekake (おでかけ): zaisen + rain radar in one agent, for
// going-out checks (user request 2026-11-17). Three display
// modes, switched by an opposite-direction swipe pair within
// 0.8 s (odk-b10/b11; the tap -> swipe switch was removed in
// odk-b13 at the user's request):
//   combo  (default): page 1 is a one-screen summary - the
//          zaisen 'single' lines on top, then (odk-b25) a
//          block with the radar wide view downsampled on
//          the left and the hourly weather as two vertical
//          columns on the right; no footer, no radar header
//          or hints on page 1, and the build rides in the
//          header line. Tapping scrolls to the full-size
//          radar (page 2) and the weather strip (page 3),
//          unchanged. The summary block shrinks when the
//          zaisen lines grow, so page 1 always fits.
//          Swipes step the radar forecast through the full
//          radar offset set 現在 -> +5 -> +10 -> +20 -> +30 ->
//          +45 -> +60 (until odk-b23 the combo stopped at
//          +30; the cap was lifted in odk-b24 at the user's
//          request).
//          A tap scrolls the column half a screen (the shell
//          steps the scroll-view's scroll-top); a tap at the
//          bottom returns to the top (odk-b17; until b16 the
//          tap cycled the forecast and the swipes scrolled).
//          BACK reloads both.
//   zaisen: the zaisen agent as-is.
//   radar:  the radar agent as-is.
// The mode switched TO keeps its previous display state.
// BACK follows the zai-b40 / rdr-b12 rule in every mode: a
// press within 3 s of the last reload or of the last tap/swipe
// passes through (exit); otherwise it reloads the current
// mode (both engines in combo).
// ASSEMBLED by tools/merge.py from aiui-zaisen (zai-b45) and
// aiui-radar (rdr-b15): engine identifiers are prefixed (z*/r*)
// and their setData calls write display buffers that
// syncDisplay() composes per mode. Port fixes by editing the
// source agent and re-running the merge script.
// odk-b1: first build.
// odk-b2: the whole column lives in a <scroll-view> whose
// scroll-top the shell drives (kensho vrf-b32/b33: no page
// scroll APIs exist, and arrow keys never scroll the inner
// view). A mode switch resets the scroll position (radar
// mode scrolls straight to its status/hint/image block).
// The zaisen footer sits in the .foot element (zai-b42).
"""

SHELL_FIELDS = """  data: {
    build: 'odk-b25',
    head: 'おでかけ 読込中…',
    L0: '', L1: '', L2: '', L3: '', L4: '', L5: '', L6: '', L7: '',
    L8: '', L9: '', L10: '', L11: '', L12: '', L13: '',
    L0c: 'line', L1c: 'line', L2c: 'line', L3c: 'line',
    L4c: 'line', L5c: 'line', L6c: 'line', L7c: 'line',
    L8c: 'line', L9c: 'line', L10c: 'line', L11c: 'line',
    L12c: 'line', L13c: 'line',
    foot: '',
    footc: 'foot',
    status: '読込中…',
    hint: '',
    imgSrc: '',
    imgClass: 'radar',
    cvClass: 'cv gone2',
    wxClass: 'cv2 gone2',
    p1Class: 'cv1 gone2',
    svTop: 0,
    pinClock: ''
  },
  // ---- odekake shell state ----
  _oMode: 'combo',
  _tapTimer: null,
  _tapLockUntil: 0,
  _swipePair: null,
  _lastReloadAt: 0,
  _lastInteractAt: 0,
  // Scroll position of the page's <scroll-view>. syncDisplay
  // echoes it into data.svTop on every compose; only a mode
  // switch or a combo swipe changes it. RADAR_TOP is the
  // offset of the radar block (status element) inside the
  // column. Since odk-b8 the '' line slots collapse (bound
  // 'gone' class), so the block sits right below the head:
  // 19+3 = 22.
  svTopVal: 0,
  RADAR_TOP: 22,
  // odk-b23: pinned clock refresh timer (see pinNow).
  _pinTimer: null,
  // Furthest the combo column may scroll (content height
  // minus the 338 px view), recomputed by syncDisplay.
  comboMaxScroll: 0,
  // odk-b22: offset of the combo radar block (the status /
  // 現在地 line) inside the column, recomputed by
  // syncDisplay from the same height model. The combo tap
  // cycles three stops: top -> this offset -> max scroll.
  comboRadarTop: 0,
  cFIdx: 0,
  // odk-b13: until the wearer taps, the combo radar starts
  // on the +10 min forecast (same default as rdr-b13).
  _cDefPending: true,
  // odk-b19: a real rain frame has been displayed in the
  // combo (canvas or PNG). Until then the combo's Kyoto
  // stage paints the embedded wide base map instead.
  _cRealPainted: false,
  // odk-b21: hourly weather strip state (combo only). The
  // listener fetches Open-Meteo (10 min cache there); the
  // strip is drawn on the second canvas from the compact
  // hours array. _wxShown drives the wxClass binding and
  // the combo scroll height.
  _wxHours: null,
  _wxAt: 0,
  _wxBusy: false,
  _wxShown: false,
  _wxCtx: null,
  // odk-b25: combo page-1 summary block (canvas cv1).
  // _p1Frame is the last combo frame's ImageData (null
  // until the first real frame paints); _p1DrawH is the
  // block's drawable height, recomputed by syncDisplay
  // from the zaisen line count so page 1 fits one screen
  // with the train lines at full size. _p1Sig plus
  // _p1PaintedFrame guard redundant repaints.
  _p1Ctx: null,
  _p1Frame: null,
  _p1PaintedFrame: null,
  _p1DrawH: 192,
  _p1Sig: '',
  rLastReqAtS: 0,
  // ---- display buffers (engines write, syncDisplay reads) ----
  zCenter: 4,
  zHeadText: '在線 読込中...',
  zFootText: '',
  zClockText: '--:--',
  zLines: [],
  zFootLine: '',
  rStatusText: '読込中…',
  rHintText: 'タップ: 切替 / スワイプ: 時刻 / バック: 再読込',
  rImgSrc: '',
  rComboStatusText: '読込中…',
  rComboImgSrc: '',
  rComboLastSrc: '',
  // odk-b16 (rdr-b15 port): canvas display state. The radar
  // engine's paintCurrent writes the *Buf pair for radar
  // mode; the combo painter uses rComboCanvasOn. syncDisplay
  // turns them into the imgClass/cvClass bindings.
  rCvClassBuf: 'cv gone2',
  rImgClassBuf: 'radar',
  rComboCanvasOn: false,
"""

SHELL_METHODS = """  // ---- odekake shell ----
  onLoad() {
    // odk-b19: the combo is the startup mode — its wide
    // here frame is what the listener should render first
    // and what prefetch should centre on.
    this.rWantView = 'widehere';
    this.rPrefView = 'widehere';
    this.zOnLoad();
    this.rOnLoad();
    this.syncDisplay();
    // odk-b23: keep the pinned clock fresh even when
    // nothing else repaints (user request 2026-12-10).
    this._pinTimer = setInterval(() => { this.setData({ pinClock: this.pinNow() }); }, 20000);
  },
  onUnload() {
    if (this._pinTimer) { clearInterval(this._pinTimer); this._pinTimer = null; }
    this.zOnUnload();
    this.rStopTimers();
    this.clearTapArm();
  },
  rStopTimers() {
    if (this.rHomeTimer) { clearTimeout(this.rHomeTimer); this.rHomeTimer = null; }
    if (this.rPollTimer) { clearTimeout(this.rPollTimer); this.rPollTimer = null; }
    if (this.rBaseTimer) { clearTimeout(this.rBaseTimer); this.rBaseTimer = null; }
    if (this.rProbeTimer) { clearTimeout(this.rProbeTimer); this.rProbeTimer = null; }
  },
  clearTapArm() {
    if (this._tapTimer) { clearTimeout(this._tapTimer); this._tapTimer = null; }
  },
  // Compose the visible fields for the current odekake mode
  // from the engine buffers. The whole column (head, zaisen
  // lines, foot, radar status, hint, radar image) lives in
  // one <scroll-view>; syncDisplay echoes the shell's scroll
  // position (svTopVal) so engine updates never move the
  // view. In radar mode svTopVal points at the radar block,
  // so the '' zaisen slots above it are scrolled past.
  // odk-b23: current time as H:MM for the pinned clock.
  pinNow() {
    const d = new Date();
    const m = d.getMinutes();
    return d.getHours() + ':' + (m < 10 ? '0' : '') + m;
  },
  syncDisplay() {
    const patch = { head: '', status: '', hint: '', imgSrc: '', foot: '', svTop: this.svTopVal, imgClass: 'radar', cvClass: 'cv gone2', wxClass: 'cv2 gone2', p1Class: 'cv1 gone2', pinClock: this.pinNow() };
    for (let k = 0; k < 14; k++) patch['L' + k] = '';
    if (this._oMode === 'zaisen') {
      patch.head = this.zHeadText;
      for (let k = 0; k < 14; k++) patch['L' + k] = this.zLines[k] || '';
      patch.foot = this.zFootLine;
    } else if (this._oMode === 'radar') {
      patch.head = 'Radar ' + this.data.build;
      patch.status = this.rStatusText;
      patch.hint = this.rHintText;
      patch.imgSrc = this.rImgSrc;
      patch.imgClass = this.rImgClassBuf;
      patch.cvClass = this.rCvClassBuf;
    } else {
      // odk-b25: page 1 header carries the build (the combo
      // footer is gone - user request 2026-12-11; until
      // odk-b24 the footer held clock + build below the
      // lines). patch.foot stays '' and collapses.
      patch.head = this.zHeadText + ' ' + this.data.build;
      const rs = this.zRenderSingle(this.zParsedTrains());
      for (let k = 0; k < 14 && k < rs.lines.length; k++) patch['L' + k] = rs.lines[k];
      patch.status = this.rComboStatusText;
      patch.hint = 'タップ: 移動 / スワイプ: 予測 / 往復: モード切替';
      patch.imgSrc = this.rComboImgSrc;
      patch.p1Class = 'cv1';
      if (this.rComboCanvasOn) { patch.cvClass = 'cv'; patch.imgClass = 'radar gone2'; }
      patch.wxClass = this._wxShown ? 'cv2' : 'cv2 gone2';
      // odk-b10: measure the composed column so the tap
      // stops can clamp at the content end — the bottom of
      // the radar image must never scroll above the bottom
      // of the screen. Heights: head 19+3, line 20/row,
      // page-1 block 208 + 8 margin (odk-b25; the combo
      // footer is gone), status 22, hint 16, image
      // 286 + 8 margin. Wrapped rows are estimated from
      // character widths (full-width = font size,
      // half-width = ~0.55x).
      let linesH = 0;
      for (let k = 0; k < 14; k++) if (patch['L' + k]) linesH += 20 * this.estRows(patch['L' + k], 19);
      let hgt = 22 + linesH + 216 + 22 + 16 + ((patch.imgSrc || this.rComboCanvasOn) ? 294 : 0) + (this._wxShown ? 212 : 0);
      this.comboMaxScroll = Math.max(0, hgt - 338);
      // odk-b22: the radar block top (the status / 現在地
      // line) from the same model: head 22 + the visible
      // single lines + the page-1 block. It is the combo
      // tap's middle stop, so it moves with the train count.
      this.comboRadarTop = Math.min(22 + linesH + 216, this.comboMaxScroll);
      // odk-b25: page 1 must fit the 338 px view with the
      // train lines at full size (user priority), so the
      // summary block's drawable height is whatever the
      // head + lines leave, capped at the canvas height.
      this._p1DrawH = Math.max(120, Math.min(200, 312 - linesH));
      // If the content shrank under the current position,
      // pull the view back to the end.
      if (this.svTopVal > this.comboMaxScroll) {
        this.svTopVal = this.comboMaxScroll;
        patch.svTop = this.svTopVal;
      }
    }
    // odk-b8: collapse every '' slot (and an '' foot) so its
    // retained height cannot push the blocks below it down.
    // Kensho vrf-b35 proved a bound class that zeroes
    // line-height/font-size/height collapses a retained slot.
    for (let k = 0; k < 14; k++) patch['L' + k + 'c'] = patch['L' + k] ? 'line' : 'line gone';
    patch.footc = patch.foot ? 'foot' : 'foot gone';
    this.setData(patch);
    // odk-b25: repaint the page-1 block when its drawable
    // height changed under a new line count (the signature
    // guard inside makes this a no-op otherwise).
    if (this._oMode === 'combo') this.p1Paint();
  },
  // Rough wrapped-row count for a text at a given font
  // size in the 448 px column (odk-b10, for the combo
  // scroll measurement).
  estRows(text, fontPx) {
    let w = 0;
    for (let i = 0; i < text.length; i++) w += text.charCodeAt(i) > 0xFF ? fontPx : fontPx * 0.55;
    return Math.max(1, Math.ceil(w / 448));
  },
  // Opposite-swipe pair (odk-b10, user spec): when a
  // swipe in the opposite direction follows within
  // 0.8 s, both swipes' own actions stand (the display
  // returns to its prior state) and the mode then
  // switches — the pair's FIRST direction picks the way:
  // down-first (down,up) = next mode, up-first (up,down)
  // = previous mode. Called after the swipe's own action
  // has been applied. Any tap or mode switch clears the
  // pending first swipe. (Since odk-b13 this pair is the
  // only gesture mode switch; the tap -> swipe switch
  // was removed at the user's request.)
  noteSwipe(down) {
    const now = Date.now();
    const prev = this._swipePair;
    this._swipePair = { down, at: now };
    if (prev && prev.down !== down && now - prev.at <= 800) {
      this._swipePair = null;
      this.switchMode(prev.down ? 1 : -1);
    }
  },
  rChanged() {
    this.rComboView();
    this.syncDisplay();
  },
  // Combo radar: the wide view of the current radar mode
  // (home -> 京都駅・広域, here -> 現在地・広域). Until
  // odk-b23 the forecast offsets were limited to
  // 0/+5/+10/+20/+30 (the +45/+60 frames stayed
  // radar-mode-only); odk-b24 lifts the cap at the user's
  // request - the combo now steps through the same full
  // offset set as radar mode. During part of the JMA
  // publication cycle the +60 frame is not out yet, so
  // the list simply runs one short, as in radar mode.
  // Mirrors rApplyView's readiness handling.
  rComboFrames() {
    return this.rFrames;
  },
  // Combo forecast stepping (odk-b17, user request): the
  // combo swipes now step the forecast like radar's
  // rStepTime (up = later, down = earlier, clamped at the
  // ends of the combo subset). Any manual step disarms
  // the +10 startup default, as a combo tap did until b16.
  cStepTime(dir) {
    this._cDefPending = false;
    const n = this.rComboFrames().length;
    if (n === 0) return;
    let i = this.cFIdx + dir;
    if (i < 0) i = 0;
    if (i >= n) i = n - 1;
    this.cFIdx = i;
    this.rComboView();
  },
  // Combo tap (odk-b22, user spec): cycle three stops —
  // the top, the radar block top (the 現在地 status line,
  // comboRadarTop) and the bottom (comboMaxScroll); from
  // the bottom the next tap returns to the top. (odk-b17
  // to b21 stepped half a screen per tap, which landed
  // between the blocks; the wearer asked for block stops.
  // If the middle stop coincides with an end, the cycle
  // degenerates to two stops.)
  tapScroll() {
    const stops = [0, this.comboRadarTop, this.comboMaxScroll];
    let next = 0;
    for (let i = 0; i < stops.length; i++) {
      if (stops[i] > this.svTopVal + 2) { next = stops[i]; break; }
    }
    this.svTopVal = next;
    this.setData({ svTop: next });
  },
  // ---- hourly weather strip (odk-b21, user request) ----
  // Combo only: below the radar, two rows of six hourly
  // cells (hour / icon / precipitation probability with a
  // proportional background fill / temperature). Top row:
  // the current hour and the next five. Bottom row: today
  // 18:00-23:00 fixed (the commute home). Data comes from
  // the listener's POST /wx/hourly (Open-Meteo, cached
  // 10 min there); this fetch is guarded the same way, and
  // rComboView calls it on every combo paint, so it lands
  // as soon as the here centre is known and stays fresh
  // while the combo is used. Any failure leaves the strip
  // hidden and the combo exactly as before.
  wxFetch() {
    if (this._wxBusy) return;
    if (this.rHereLat == null || this.rHereLon == null) return;
    if (this._wxHours && Date.now() - this._wxAt < 600000) return;
    this._wxBusy = true;
    try {
      wx.request({
        url: this.rBase.replace('radar/', '') + 'wx/hourly',
        method: 'POST',
        header: { 'X-Talk-Token': this.rToken, 'content-type': 'application/json' },
        data: { lat: this.rHereLat, lon: this.rHereLon },
        success: (res) => {
          this._wxBusy = false;
          try {
            const d = typeof res.data === 'string' ? JSON.parse(res.data) : res.data;
            if (d && d.hours && d.hours.length) {
              this._wxHours = d.hours;
              this._wxAt = Date.now();
              this._wxShown = true;
              this.wxDraw();
              this.p1Paint();
              this.syncDisplay();
            }
          } catch (e) {}
        },
        fail: () => { this._wxBusy = false; }
      });
    } catch (e) { this._wxBusy = false; }
  },
  wxText(ctx, s, cx, y, size) {
    try { ctx.font = size + 'px sans-serif'; } catch (e) {}
    if (ctx.setFontSize) { try { ctx.setFontSize(size); } catch (e) {} }
    let w = 0;
    try { w = ctx.measureText(s).width; } catch (e) {}
    const x = w ? cx - w / 2 : cx;
    ctx.fillStyle = '#000000';
    const offs = [[-1, 0], [1, 0], [0, -1], [0, 1], [-1, -1], [1, -1], [-1, 1], [1, 1]];
    for (let i = 0; i < offs.length; i++) ctx.fillText(s, x + offs[i][0], y + offs[i][1]);
    ctx.fillStyle = '#40FF5E';
    ctx.fillText(s, x, y);
  },
  wxCloud(ctx, cx, cy, s) {
    ctx.beginPath();
    ctx.arc(cx - 9 * s, cy + 3 * s, 6 * s, 0, Math.PI * 2);
    ctx.arc(cx, cy - 3 * s, 8 * s, 0, Math.PI * 2);
    ctx.arc(cx + 9 * s, cy + 3 * s, 6 * s, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillRect(cx - 15 * s, cy + 3 * s, 30 * s, 6 * s);
  },
  wxIcon(ctx, code, cx, cy) {
    ctx.fillStyle = '#40FF5E';
    const sun = (ox, oy, s) => {
      ctx.beginPath(); ctx.arc(cx + ox, cy + oy, 6 * s, 0, Math.PI * 2); ctx.fill();
      for (let i = 0; i < 8; i++) {
        const a = i * Math.PI / 4;
        ctx.save();
        ctx.translate(cx + ox, cy + oy);
        ctx.rotate(a);
        ctx.fillRect(8 * s, -1 * s, 4 * s, 2 * s);
        ctx.restore();
      }
    };
    if (code === 0 || code === 1) { sun(0, 0, 1); return; }
    if (code === 2) { sun(-7, -6, 0.75); this.wxCloud(ctx, cx + 3, cy + 5, 0.85); return; }
    this.wxCloud(ctx, cx, cy - 2, 1);
    if (code === 45 || code === 48) {
      ctx.fillRect(cx - 13, cy + 12, 26, 2);
      ctx.fillRect(cx - 10, cy + 17, 20, 2);
      return;
    }
    if (code === 95 || code === 96 || code === 99) {
      ctx.beginPath();
      ctx.moveTo(cx + 2, cy + 8);
      ctx.lineTo(cx - 4, cy + 18);
      ctx.lineTo(cx + 1, cy + 18);
      ctx.lineTo(cx - 2, cy + 26);
      ctx.lineTo(cx + 6, cy + 15);
      ctx.lineTo(cx + 1, cy + 15);
      ctx.closePath();
      ctx.fill();
      return;
    }
    const snow = (code >= 71 && code <= 77) || code === 85 || code === 86;
    for (let i = -1; i <= 1; i++) {
      const dx = i * 10;
      if (snow) {
        ctx.save();
        ctx.translate(cx + dx, cy + 14);
        ctx.fillRect(-1, -5, 2, 10);
        ctx.rotate(Math.PI / 3);
        ctx.fillRect(-1, -5, 2, 10);
        ctx.rotate(Math.PI / 3);
        ctx.fillRect(-1, -5, 2, 10);
        ctx.restore();
      } else {
        ctx.save();
        ctx.translate(cx + dx, cy + 10);
        ctx.rotate(0.35);
        ctx.fillRect(-1, 0, 2, 9);
        ctx.restore();
      }
    }
  },
  wxDraw() {
    if (!this._wxHours) return;
    let ctx = this._wxCtx;
    if (!ctx) {
      try { ctx = wx.createCanvasContext('cv2'); } catch (e) { return; }
      if (!ctx) return;
      this._wxCtx = ctx;
    }
    const byLt = {};
    for (let i = 0; i < this._wxHours.length; i++) byLt[this._wxHours[i].lt] = this._wxHours[i];
    const pad = (n) => (n < 10 ? '0' : '') + n;
    const keyOf = (d) => d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + 'T' + pad(d.getHours());
    const now = new Date();
    const rows = [[], []];
    for (let i = 0; i < 6; i++) {
      const d = new Date(now.getTime());
      d.setHours(d.getHours() + i);
      rows[0].push(d);
      const e = new Date(now.getTime());
      e.setHours(18 + i, 0, 0, 0);
      rows[1].push(e);
    }
    ctx.fillStyle = '#000000';
    ctx.fillRect(0, 0, 448, 204);
    ctx.fillStyle = '#0E3316';
    ctx.fillRect(0, 101, 448, 1);
    const CW = 448 / 6;
    for (let r = 0; r < 2; r++) {
      const y0 = r * 102;
      for (let c = 0; c < 6; c++) {
        const d = rows[r][c];
        const cx = CW * c + CW / 2;
        const h = byLt[keyOf(d)];
        this.wxText(ctx, d.getHours() + '時', cx, y0 + 16, 14);
        if (!h) {
          this.wxText(ctx, '--', cx, y0 + 71, 13);
          continue;
        }
        this.wxIcon(ctx, h.c, cx, y0 + 36);
        // Precipitation probability: the cell background
        // fills horizontally in proportion (user spec),
        // outlined text on top so it stays readable.
        ctx.fillStyle = '#0A2A12';
        ctx.fillRect(CW * c + 2, y0 + 56, CW - 4, 18);
        if (h.p > 0) {
          ctx.fillStyle = '#1E9E42';
          ctx.fillRect(CW * c + 2, y0 + 56, (CW - 4) * Math.min(100, h.p) / 100, 18);
        }
        this.wxText(ctx, h.p >= 0 ? (h.p + '%') : '--%', cx, y0 + 70, 13);
        this.wxText(ctx, h.t + '℃', cx, y0 + 94, 14);
      }
    }
  },
  // ---- combo page-1 summary block (odk-b25) ----
  // One-screen summary under the zaisen lines: the current
  // wide frame downsampled on the left (clouds readable,
  // baked text not - user-accepted 2026-12-11) and the
  // hourly weather as two vertical columns on the right
  // (now+6h, today 18:00+6h, same data as the strip).
  // _p1DrawH (set by syncDisplay) shrinks with the train
  // line count so page 1 always fits; the canvas itself
  // is a fixed 448x208 and only its top _p1DrawH rows are
  // drawn. Before the first real frame (base-map stage,
  // whose PNG cannot be decoded in-page) the radar area
  // shows a loading note; a keep-frame interim keeps the
  // previous small frame, like the full-size painter.
  p1Paint() {
    if (this._oMode !== 'combo') return;
    const drawH = this._p1DrawH || 192;
    const sig = drawH + '|' + this._wxAt + '|' + (this._p1Frame ? 'f' : '-');
    if (sig === this._p1Sig && this._p1PaintedFrame === this._p1Frame) return;
    let ctx = this._p1Ctx;
    if (!ctx) {
      try { ctx = wx.createCanvasContext('cv1'); } catch (e) { return; }
      if (!ctx) return;
      this._p1Ctx = ctx;
    }
    this._p1Sig = sig;
    this._p1PaintedFrame = this._p1Frame;
    ctx.fillStyle = '#000000';
    ctx.fillRect(0, 0, 448, 208);
    const radarW = Math.min(288, Math.floor(drawH * 448 / 286));
    const radarH = Math.floor(radarW * 286 / 448);
    if (this._p1Frame) {
      const small = this.p1Downsample(ctx, this._p1Frame, radarW, radarH);
      if (small) ctx.putImageData(small, 6, 0);
    } else {
      this.p1Text(ctx, 'レーダー読込中…', 6 + radarW / 2, drawH / 2, 13, true);
    }
    if (!this._wxHours) return;
    const byLt = {};
    for (let i = 0; i < this._wxHours.length; i++) byLt[this._wxHours[i].lt] = this._wxHours[i];
    const pad = (n) => (n < 10 ? '0' : '') + n;
    const keyOf = (d) => d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + 'T' + pad(d.getHours());
    const now = new Date();
    const x0 = 6 + radarW + 8;
    const colW = Math.floor((442 - x0 - 4) / 2);
    const rowH = drawH / 6;
    for (let c = 0; c < 2; c++) {
      const x = x0 + c * (colW + 4);
      for (let r = 0; r < 6; r++) {
        const d = new Date(now.getTime());
        if (c === 0) d.setHours(d.getHours() + r);
        else d.setHours(18 + r, 0, 0, 0);
        const y = r * rowH;
        const h = byLt[keyOf(d)];
        ctx.fillStyle = '#0A2A12';
        ctx.fillRect(x, y, colW, rowH - 3);
        if (h && h.p > 0) {
          ctx.fillStyle = '#1E9E42';
          ctx.fillRect(x, y, colW * Math.min(100, h.p) / 100, rowH - 3);
        }
        this.p1Text(ctx, d.getHours() + '時', x + 4, y + 13, 12, false);
        if (h) {
          this.p1Icon(ctx, h.c, x + colW - 15, y + 11);
          this.p1Text(ctx, (h.p >= 0 ? h.p + '%' : '--%') + ' ' + h.t + '°', x + 4, y + rowH - 6, 12, false);
        } else {
          this.p1Text(ctx, '--', x + 4, y + rowH - 6, 12, false);
        }
      }
    }
  },
  p1Text(ctx, s, x, y, size, center) {
    try { ctx.font = size + 'px sans-serif'; } catch (e) {}
    if (ctx.setFontSize) { try { ctx.setFontSize(size); } catch (e) {} }
    let tx = x;
    if (center) {
      let w = 0;
      try { w = ctx.measureText(s).width; } catch (e) {}
      if (w) tx = x - w / 2;
    }
    ctx.fillStyle = '#40FF5E';
    ctx.fillText(s, tx, y);
  },
  // wxIcon geometry at 0.62 scale for the narrow columns.
  p1Icon(ctx, code, cx, cy) {
    const k = 0.62;
    ctx.fillStyle = '#40FF5E';
    const sun = (ox, oy, s) => {
      ctx.beginPath(); ctx.arc(cx + ox, cy + oy, 6 * s, 0, Math.PI * 2); ctx.fill();
      for (let i = 0; i < 8; i++) {
        const a = i * Math.PI / 4;
        ctx.save();
        ctx.translate(cx + ox, cy + oy);
        ctx.rotate(a);
        ctx.fillRect(8 * s, -1 * s, 4 * s, 2 * s);
        ctx.restore();
      }
    };
    if (code === 0 || code === 1) { sun(0, 0, k); return; }
    if (code === 2) { sun(-7 * k, -6 * k, 0.75 * k); this.wxCloud(ctx, cx + 3 * k, cy + 5 * k, 0.85 * k); return; }
    this.wxCloud(ctx, cx, cy - 2 * k, k);
    if (code === 45 || code === 48) {
      ctx.fillRect(cx - 13 * k, cy + 12 * k, 26 * k, 2);
      ctx.fillRect(cx - 10 * k, cy + 17 * k, 20 * k, 2);
      return;
    }
    if (code === 95 || code === 96 || code === 99) {
      ctx.beginPath();
      ctx.moveTo(cx + 2 * k, cy + 8 * k);
      ctx.lineTo(cx - 4 * k, cy + 18 * k);
      ctx.lineTo(cx + 1 * k, cy + 18 * k);
      ctx.lineTo(cx - 2 * k, cy + 26 * k);
      ctx.lineTo(cx + 6 * k, cy + 15 * k);
      ctx.lineTo(cx + 1 * k, cy + 15 * k);
      ctx.closePath();
      ctx.fill();
      return;
    }
    const snow = (code >= 71 && code <= 77) || code === 85 || code === 86;
    for (let i = -1; i <= 1; i++) {
      const dx = i * 10 * k;
      if (snow) {
        ctx.save();
        ctx.translate(cx + dx, cy + 14 * k);
        ctx.fillRect(-1, -5 * k, 2, 10 * k);
        ctx.rotate(Math.PI / 3);
        ctx.fillRect(-1, -5 * k, 2, 10 * k);
        ctx.rotate(Math.PI / 3);
        ctx.fillRect(-1, -5 * k, 2, 10 * k);
        ctx.restore();
      } else {
        ctx.save();
        ctx.translate(cx + dx, cy + 10 * k);
        ctx.rotate(0.35);
        ctx.fillRect(-1, 0, 2, 9 * k);
        ctx.restore();
      }
    }
  },
  // Area-average downsample of a 448x286 frame (green
  // channel only; frames are (0,G,0,255) by construction).
  p1Downsample(ctx, im, dw, dh) {
    let out;
    try { out = ctx.createImageData(dw, dh); } catch (e) { return null; }
    const sd = im.data, dd = out.data;
    const SW = 448, SH = 286;
    for (let y = 0; y < dh; y++) {
      const sy0 = Math.floor(y * SH / dh);
      let sy1 = Math.floor((y + 1) * SH / dh);
      if (sy1 <= sy0) sy1 = sy0 + 1;
      for (let x = 0; x < dw; x++) {
        const sx0 = Math.floor(x * SW / dw);
        let sx1 = Math.floor((x + 1) * SW / dw);
        if (sx1 <= sx0) sx1 = sx0 + 1;
        let sum = 0, n = 0;
        for (let sy = sy0; sy < sy1; sy++) {
          let j = (sy * SW + sx0) * 4 + 1;
          for (let sx = sx0; sx < sx1; sx++) { sum += sd[j]; j += 4; n++; }
        }
        const o = (y * dw + x) * 4;
        dd[o] = 0;
        dd[o + 1] = Math.round(sum / n);
        dd[o + 2] = 0;
        dd[o + 3] = 255;
      }
    }
    return out;
  },
  rComboView() {
    this.wxFetch();
    const key = this.rMode === 'home' ? 'wide' : 'widehere';
    const label = this.rMode === 'home' ? '京都駅・広域' : '現在地・広域';
    const frames = this.rComboFrames();
    if (this.cFIdx >= frames.length) this.cFIdx = frames.length - 1;
    if (this.cFIdx < 0) this.cFIdx = 0;
    // odk-b13: the startup (and BACK-reload) default is the
    // +10 forecast, until the wearer taps through the cycle.
    if (this._cDefPending) {
      const di = frames.findIndex(f => f.off === 10);
      if (di >= 0) { this.cFIdx = di; this._cDefPending = false; }
    }
    const f = frames[this.cFIdx] || frames[0] || { off: 0, vt: '', display: '' };
    const ready = this.rMode === 'home' ? this.rHomeReady : this.rHereReady;
    if (!ready) {
      // odk-b20 (rdr-b17 port): in the Kyoto stage, before
      // any real frame, the combo shows the BUNDLED wide
      // base map asset — no network at all. After a real
      // frame the keep-frame branch below takes over
      // (a BACK reload must not swap back to the base map).
      if (this.rMode === 'home' && !this._cRealPainted) {
        this.rComboCanvasOn = false;
        this.rComboImgSrc = '/assets/base_wide.png';
        this.rComboStatusText = label + ' の地図（作成中…）' + this.rProbeText();
        return;
      }
      if (this.rComboCanvasOn || this.rComboLastSrc) {
        this.rComboStatusText = label + '（更新中…）' + this.rProbeText();
        return;
      }
      const bust = this.rMode === 'here' && this.rBasesAt ? ('?v=' + this.rBasesAt) : '';
      this.rComboImgSrc = this.rBase + 'base_' + key + '.png' + bust;
      this.rComboStatusText = label + ' の地図（作成中…）' + this.rProbeText();
      return;
    }
    // odk-b16 (rdr-b15 port): the combo wide frame paints
    // on the shared canvas when its pixels are cached —
    // a combo forecast step then repaints instantly, like
    // radar mode. Only paint while combo is the visible mode;
    // in other modes just keep the buffers current (the
    // mode-entry rComboView call paints). A failed frame
    // falls back to the PNG <image>, as in rPaintCurrent.
    const status = label + '  ' + (f.off ? ('+' + f.off + '分予測 ' + f.display) : (f.display + ' の雨雲'));
    const ckey = this.rKeyOf(this.rMode, key, f);
    const im = this.rPix[ckey];
    if (im && this._oMode === 'combo') {
      const ctx = this.rEnsureCtx();
      if (ctx) {
        ctx.putImageData(im, 0, 0);
        this.rComboCanvasOn = true;
        this._cRealPainted = true;
        this.rComboStatusText = status;
        this._p1Frame = im;
        this.p1Paint();
        return;
      }
      this.rPixFail[ckey] = true;
    }
    if (im && this._oMode !== 'combo') {
      this._p1Frame = im;
      this.rComboStatusText = status;
      return;
    }
    // odk-b18: PNG interim — while the selected frame's
    // pixels are still queued (or failed), show its PNG,
    // as rPaintCurrent does on the radar page. Until b17
    // this branch required pixFail, so after a BACK
    // reload (which clears the pixel cache) the combo
    // sat at 読込中…/base map until the wide view's .z
    // arrived (~8th in the prefetch queue).
    if (this.rPixFail[ckey] || f.vt) {
      const suffix = f.off ? ('_p' + f.off) : '';
      const q = f.vt ? ('?v=' + f.vt) : '';
      const src = this.rBase + key + suffix + '.png' + q;
      this.rComboLastSrc = src;
      this.rComboImgSrc = src;
      this.rComboCanvasOn = false;
      this._cRealPainted = true;
      this.rComboStatusText = status;
      return;
    }
    if (this.rComboCanvasOn) {
      this.rComboStatusText = label + '（読込中…）';
      return;
    }
    const bust2 = this.rMode === 'here' && this.rBasesAt ? ('?v=' + this.rBasesAt) : '';
    this.rComboImgSrc = this.rBase + 'base_' + key + '.png' + bust2;
    this.rComboStatusText = label + ' の地図（作成中…）' + this.rProbeText();
  },
  // One physical tap, detected as in radar (GlobalHook arm +
  // Enter confirm, 700 ms lockout). The tap applies its
  // mode-local action immediately. (Until odk-b12 a swipe
  // within 3 s reverted the tap and switched mode instead;
  // odk-b13 removed that at the user's request — the
  // opposite-swipe pair is the only gesture mode switch.)
  fireTap() {
    this._tapLockUntil = Date.now() + 700;
    this._lastInteractAt = Date.now();
    this._swipePair = null;
    if (this._oMode === 'combo') {
      this.tapScroll();
    } else if (this._oMode === 'zaisen') {
      this.zMode = this.zMode === 'single' ? 'focus' : this.zMode === 'focus' ? 'omit' : this.zMode === 'omit' ? 'all' : 'single';
      this.zApplyHead();
      this.zRender();
    } else {
      this.rCycleView();
    }
    this.syncDisplay();
  },
  switchMode(dir) {
    this._swipePair = null;
    const order = ['combo', 'zaisen', 'radar'];
    let i = order.indexOf(this._oMode);
    i = (i + dir + order.length) % order.length;
    this._oMode = order[i];
    this.rWantView = this._oMode === 'combo' ? 'widehere' : '';
    this.rPrefView = this._oMode === 'combo' ? 'widehere' : '';
    // Every mode starts from its top: combo/zaisen from the
    // column head, radar from its status/hint/image block.
    this.svTopVal = this._oMode === 'radar' ? this.RADAR_TOP : 0;
    this.enterMode();
    this.syncDisplay();
  },
  // On entering a mode, refresh whichever engine went stale
  // while it was off-screen (mirrors each agent's open-time
  // behaviour without resetting its display state).
  enterMode() {
    if (this._oMode !== 'radar') this.zEnsureFresh();
    if (this._oMode !== 'zaisen') this.rEnsureFresh();
    if (this._oMode === 'radar') this.rApplyView();
    if (this._oMode === 'combo') this.rComboView();
  },
  zEnsureFresh() {
    if (!this.zAutoActive()) {
      this.zStartAutoReload();
      this.zFetchData();
    }
  },
  rEnsureFresh() {
    const nowS = Math.floor(Date.now() / 1000);
    if (nowS - this.rLastReqAtS < 600) return;
    this.rLastReqAtS = nowS;
    this.rStartProbes();
    this.rPostOpenPing();
    if (!this.rHomeReady) this.rPollHomeFresh();
    if (this.rHereLat != null && this.rHereLon != null) {
      this.rHereReqAt = nowS;
      try {
        wx.request({
          url: this.rBase + 'request',
          method: 'POST',
          header: { 'X-Talk-Token': this.rToken, 'content-type': 'application/json' },
          data: { lat: this.rHereLat, lon: this.rHereLon },
          success: () => {},
          fail: () => {}
        });
      } catch (e) {}
      this.rHereReady = false;
      this.rPollLeft = 40;
      this.rBaseLeft = 40;
      this.rPollHereBase();
      this.rPollHere();
    }
  },
  // DEBUG drive (user suggestion 2026-11-17): the daemon's
  // send_key cadence (~5 s per token) cannot fit the 0.8 s
  // swipe-pair window, so development verification drives
  // mode switches with a dedicated key. Measured facts
  // (kensho vrf-b34 keylog, 2026-11-18): ink key events
  // carry ONLY `code` (key / keyCode are always undefined);
  // a physical temple swipe delivers GlobalHook, then
  // ArrowRight/Left x1-2 and ArrowDown/Up x1 — the count
  // varies, so count-based fingerprints are unreliable;
  // daemon scan 149 (SETTINGS) delivers a 'Shortcut'
  // keyDOWN only, which a temple swipe can never produce;
  // scan 148 and letter scans deliver nothing. Hence:
  // 'Shortcut' (onKeyDown) = next mode. Development exit
  // needs no page support: the launcher is brought forward
  // over adb (am start SpriteMainActivity).
  onKeyDown(event) {
    const code = event && event.code;
    if (code === 'ArrowUp' || code === 'ArrowDown'
        || code === 'ArrowLeft' || code === 'ArrowRight') {
      // A swipe's first arrow keyDOWN cancels the pending
      // tap arm (odk-b7): a long swipe's ArrowDown keyUP can
      // land past the tap window (its horizontal repeats
      // stretch the sequence), but the first arrow keyDOWN
      // arrives early — the tap must not fire for a swipe.
      this.clearTapArm();
    }
    if (code === 'Shortcut') {
      this._lastInteractAt = Date.now();
      this.clearTapArm();
      this.switchMode(1);
    }
  },
  onKeyUp(event) {
    const code = event && event.code;
    const kc = event && (typeof event.keyCode === 'number' ? event.keyCode
      : (typeof event.which === 'number' ? event.which : -1));
    // BT keyboard only: a = next mode, s = previous mode.
    // (Daemon-sent letter scans never reach the page; the
    // daemon drives via 'Shortcut' in onKeyDown instead.)
    const key = event && event.key;
    if (code === 'KeyA' || key === 'a' || kc === 65) {
      event.preventDefault();
      this._lastInteractAt = Date.now();
      this.clearTapArm();
      this.switchMode(1);
      return;
    }
    if (code === 'KeyS' || key === 's') {
      event.preventDefault();
      this._lastInteractAt = Date.now();
      this.clearTapArm();
      this.switchMode(-1);
      return;
    }
    // BACK: reload the current mode (both engines in combo).
    // A press within 3 s of the last reload, tap or swipe is
    // left unconsumed so the OS exit sequence can proceed
    // (zai-b40 / rdr-b12 rule, confirmed for odekake).
    if (code === 'Backspace' || code === 'Escape' || code === 'BrowserBack'
        || code === 'Back' || code === 'GoBack' || kc === 4 || kc === 27) {
      if (Date.now() - this._lastReloadAt < 3000
          || Date.now() - this._lastInteractAt < 3000) return;
      event.preventDefault();
      this._lastReloadAt = Date.now();
      if (this._oMode === 'combo') {
        this.zStartAutoReload();
        this.zFetchData();
        // zai-b44 port: a BACK reload re-checks location.
        this.zProbeLocation(true);
        this.zRender();
        this._cDefPending = true;
        this.rReload();
      } else if (this._oMode === 'zaisen') {
        this.zStartAutoReload();
        this.zFetchData();
        this.zProbeLocation(true);
        this.zRender();
      } else {
        this.rReload();
      }
      this.syncDisplay();
      return;
    }
    if (code === 'GlobalHook') {
      event.preventDefault();
      if (Date.now() < this._tapLockUntil) return;
      if (this._tapTimer) return;
      this._tapTimer = setTimeout(() => { this._tapTimer = null; this.fireTap(); }, 500);
      return;
    }
    if (code === 'Enter') {
      event.preventDefault();
      if (Date.now() < this._tapLockUntil) return;
      this.clearTapArm();
      this.fireTap();
      return;
    }
    if (code === 'ArrowLeft' || code === 'ArrowRight') {
      // Horizontal swipe components: not page actions, but
      // they prove a gesture is a swipe — cancel any pending
      // tap arm (odk-b7, belt-and-braces with onKeyDown).
      this.clearTapArm();
      return;
    }
    if (code === 'ArrowUp' || code === 'ArrowDown') {
      const down = code === 'ArrowDown';
      this._lastInteractAt = Date.now();
      this.clearTapArm();
      event.preventDefault();
      if (this._oMode === 'combo') this.cStepTime(down ? -1 : 1);
      else if (this._oMode === 'zaisen') this.zMove(down ? 1 : -1);
      else this.rStepTime(down ? -1 : 1);
      this.syncDisplay();
      // An opposite swipe within 0.8 s switches the mode
      // after both actions have been applied (odk-b10).
      this.noteSwipe(down);
    }
  }
"""

TEMPLATE = """<page>
  <view class="container">
    <scroll-view class="sv" scroll-y="true" scroll-top="{{ svTop }}">
    <text class="head">{{ head }}</text>
    <text class="{{ L0c }}">{{ L0 }}</text>
    <text class="{{ L1c }}">{{ L1 }}</text>
    <text class="{{ L2c }}">{{ L2 }}</text>
    <text class="{{ L3c }}">{{ L3 }}</text>
    <text class="{{ L4c }}">{{ L4 }}</text>
    <text class="{{ L5c }}">{{ L5 }}</text>
    <text class="{{ L6c }}">{{ L6 }}</text>
    <text class="{{ L7c }}">{{ L7 }}</text>
    <text class="{{ L8c }}">{{ L8 }}</text>
    <text class="{{ L9c }}">{{ L9 }}</text>
    <text class="{{ L10c }}">{{ L10 }}</text>
    <text class="{{ L11c }}">{{ L11 }}</text>
    <text class="{{ L12c }}">{{ L12 }}</text>
    <text class="{{ L13c }}">{{ L13 }}</text>
    <text class="{{ footc }}">{{ foot }}</text>
    <canvas id="cv1" width="448" height="208" class="{{ p1Class }}"></canvas>
    <text class="sub">{{ status }}</text>
    <text class="hint">{{ hint }}</text>
    <image class="{{ imgClass }}" src="{{ imgSrc }}"></image>
    <canvas id="cv" width="448" height="286" class="{{ cvClass }}"></canvas>
    <canvas id="cv2" width="448" height="204" class="{{ wxClass }}"></canvas>
    </scroll-view>
    <text class="pinSh pinSh1">{{ pinClock }}</text>
    <text class="pinSh pinSh2">{{ pinClock }}</text>
    <text class="pinSh pinSh3">{{ pinClock }}</text>
    <text class="pinSh pinSh4">{{ pinClock }}</text>
    <text class="pinClock">{{ pinClock }}</text>
  </view>
</page>

<style>
.container {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  justify-content: flex-start;
  height: 100vh;
  padding: 6px;
}

.sv {
  width: 448px;
  height: 338px;
}

.pinClock {
  position: fixed;
  top: 6px;
  right: 6px;
  color: #40FF5E;
  font-size: 15px;
  line-height: 20px;
}

.pinSh {
  position: fixed;
  color: #000000;
  font-size: 15px;
  line-height: 20px;
}

.pinSh1 {
  top: 5px;
  right: 6px;
}

.pinSh2 {
  top: 7px;
  right: 6px;
}

.pinSh3 {
  top: 6px;
  right: 5px;
}

.pinSh4 {
  top: 6px;
  right: 7px;
}

.head {
  color: #40FF5E;
  font-size: 17px;
  line-height: 19px;
  margin-bottom: 3px;
}

.line {
  color: #40FF5E;
  font-size: 19px;
  line-height: 20px;
}

.foot {
  color: #40FF5E99;
  font-size: 15px;
  line-height: 17px;
  margin-top: 3px;
}

.gone {
  line-height: 0px;
  font-size: 0px;
  height: 0px;
  margin-top: 0px;
}

.sub {
  color: #40FF5E99;
  font-size: 18px;
  line-height: 22px;
}

.hint {
  color: #40FF5E99;
  font-size: 13px;
  line-height: 16px;
}

.radar {
  width: 448px;
  height: 286px;
  margin: 4px 0;
}

.cv {
  width: 448px;
  height: 286px;
  margin: 4px 0;
}

.cv2 {
  width: 448px;
  height: 204px;
  margin: 4px 0;
}

.cv1 {
  width: 448px;
  height: 208px;
  margin: 4px 0;
}

.gone2 {
  width: 0;
  height: 0;
  margin: 0;
  font-size: 0;
  line-height: 0;
}
</style>
"""

out = []
out.append('<script def>\n{\n  "navigationBarTitleText": "Odekake"\n}\n</script>\n')
out.append('<script setup>\n')
out.append(HEADER)
out.append(z_consts)
out.append(r_inflate + '\n')
out.append('export default {\n')
out.append(SHELL_FIELDS)
out.append(z_members + '\n')
out.append('  // ---- radar engine (rdr-b15, prefixed r*) ----\n')
out.append(r_comment + '\n')
out.append(r_members + '\n')
out.append(SHELL_METHODS)
out.append('}\n</script>\n\n')
out.append(TEMPLATE)
open(OUT, 'w', encoding='utf-8').write(''.join(out))
print('wrote', OUT)
