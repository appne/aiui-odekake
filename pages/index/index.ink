<script def>
{
  "navigationBarTitleText": "Odekake"
}
</script>
<script setup>
// odekake (おでかけ): zaisen + rain radar in one agent, for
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
// Keihan Main Line stations, display order = Demachiyanagi (top) to Yodoyabashi.
// Diagram grid: station KHn occupies rows firstRow..firstRow+2,
// firstRow = 1 + (42 - n) * 3  (verified against the official page HTML).
// Row offset inside a station block (verified against live data 2026-10-31):
//   offset 0 = AT that station, offset 1/2 = in the section between that
//   station and the next station toward Yodoyabashi.
// Display rules (zai-b23):
//   - Train position lines show the car count (live carsOfTrain)
//     right after the type for every train, e.g. ↑準急8 出町柳行,
//     so 4/7/8-car trains are all identifiable there.
//   - In the next-departures display, a 4-car train (from the live
//     feed's carsOfTrain; known only while the train is running) is
//     marked with a '.' right after its type kanji, e.g. a 4-car
//     sub-express to Yodoyabashi shows as 準.淀5. Short trains stop
//     at different platform positions, so they are worth spotting
//     at a glance. (zai-b20/b21 tried boxing a kanji with U+20DE
//     COMBINING ENCLOSING SQUARE; on the glasses it rendered as a
//     blank gap — combining enclosing marks do not zRender there.)
//   - Next-departure countdown: a train normally drops off 1 minute
//     after its (delay-adjusted) departure time, showing '-' during
//     that minute. But while fresh live position data says the train
//     has not departed this station yet (still approaching it or
//     stopped at it), it stays listed as '-' past that minute.
//   - No blank lines: stations and trains are packed into a flat line list.
//   - The visible window never starts on a train line: if it would, the
//     window is shifted up to that train's station line.
//   - A train stopped at a station is wrapped in [ ].
//   - A stopped train waiting for a following train to pass it at that
//     station is wrapped in [[ ]] (judged from the official timetable:
//     startTimeList.json joined by wdfBlockNo; a station entry with a real
//     departure time = stop, "99:99" or absent = pass). Only stations with
//     passing facilities can host an overtake (OVERTAKE below); e.g.
//     Kiyomizu-Gojo has no refuge platform, so no [[ ]] there.
// Display rules (zai-b24):
//   - Departure types no longer depend on the live position join
//     alone (startTimeList.json carries no type field, so a train
//     that had not started running showed no type). TYPE_TABLE below
//     is generated from Keihan's official all-trains timetable PDFs:
//     each timetable entry is matched by its stop pattern
//     (dir|dest|stop set over the 42 stations) and annotated with
//     __type when the timetable is fetched. The live feed's type
//     still wins when the train is running (it reflects same-day
//     changes); the table covers everything else, including trains
//     that have not departed yet.
//   - If the table's coverage of the fetched timetable (share of
//     main-line services it can type) drops under 85%, the header
//     gains a "⚠種別表" suffix: the timetable in use no longer
//     matches the table (a diagram revision, most likely) and the
//     table needs regenerating (tools/type-table/).
// zai-b25: the timetable cache is keyed to the service date. The
// timetable file is a per-day operations file (weekday and holiday
// diagrams carry different trains and number assignments), so a
// cache is only reused while the position file's date matches the
// date the cache was fetched for; a new service day refetches once.
// (The old week-long cache let a holiday file drive a Monday
// morning's countdowns on 2026-11-02: the train-number join failed
// across the board and every countdown item lost its type.)
// zai-b26: the "date" in that key is the SERVICE date with a 03:00
// boundary (see zServiceDateStr): the last trains run past midnight
// (the timetable file spans 05:01-24:30, written as 24:xx), so
// between 00:00 and 03:00 the files still carry the previous
// service day even though their timestamps show the new calendar
// date. The same service date also drives the type table's
// weekday/holiday choice.
// zai-b29:
//   - Position-load failures no longer guess "メンテナンス中かも":
//     every failure kind (maintenance HTML, request failure,
//     exception) shows "読込失敗 最終H:MM" with the last successful
//     position file's creation time (hour without leading zero);
//     before the first successful load of the session it is just
//     "読込失敗".
//   - Third display mode: trains stay unfiltered, but stations
//     whose block holds no train are omitted (the centred station
//     always stays, as in focused mode). The Enter cycle (while
//     auto-reload is active) is now focus -> all -> omit -> focus;
//     the agent still starts in focus mode.
// zai-b30: the header tail shows the current display mode as one
// kanji (注 = focus, 全 = all, 省 = omit), before the type-table
// warning: with many trains running, 'all' and 'omit' zRender almost
// identically, so the mode needs to be visible at a glance.
// zai-b31: fourth display mode 'single' (単): only the centred
// station, any trains stopped there, and the single nearest train
// per direction that stops at the centred station (each shown with
// the station line of the block it is running in; a train already
// in the centred station's own section toward Yodoyabashi gets no
// extra station line). 'single' is the startup default, and the
// Enter cycle is single -> focus -> omit -> all -> single.
// zai-b32: walking-safety trim: in 'single' mode the approaching
// trains' station lines show the station name only (no next-train
// countdowns; those stay on the centred station's line), and the
// header font shrinks below the station lines (24px -> 17px, all
// modes) so the header reads as metadata, not content.
// zai-b33: two fixes. (A) Nakanoshima-line trains are placed by
// the position feed on the Kitahama / Yodoyabashi block rows
// (121+) while approaching Temmabashi on the branch; their
// timetables carry no Kitahama, so the stop filter dropped them
// and 'single' showed nothing at Kitahama. They are now
// attributed to Temmabashi's block (see zParsedTrains). (B) The
// timetable fetch now retries (at most once a minute) while it
// is still missing, instead of leaving the whole session
// unfiltered after one failed attempt.
// zai-b35: reload pacing, at the user's request. (A) A reload is
// skipped when the previous reload started less than 10 seconds
// ago (RELOAD_GUARD_MS; zFetchData used to carry a 2-second guard).
// (B) After a position-load failure, one extra reload is
// scheduled RETRY_MS later instead of waiting for the next
// 90-second tick; the retry chains while loads keep failing
// and is cancelled by the next success.
// zai-b43: RETRY_MS shortened 30 s -> 10 s, at the user's
// request (ring memo, 2026-11-25: "on load failure, reload
// after 10 seconds"). The 10 s reload guard cannot swallow
// the retry: it is scheduled from the failure callback, so it
// fires at least RETRY_MS after the failed fetch started.
// zai-b44: a BACK reload also re-checks the current location
// (user request 2026-11-27): zProbeLocation(true) recentres
// on the nearest station when it changed, even after manual
// scrolling. The 90 s auto-reload ticks and the failure
// retry do NOT probe location.
// zai-b45: two user requests (2026-12-10). (A) The 10 s
// reload guard (RELOAD_GUARD_MS, zai-b35) is REMOVED: it
// was added when the reload action still doubled as the
// display-mode change; mode changes live on the tap now,
// so a reload always fetches. (B) Failure retry pacing:
// the first retry fires 2 s after a failure
// (RETRY_FIRST_MS); while failures keep chaining, later
// retries stay at RETRY_MS (10 s). The streak resets on
// the next success (zClearRetry).
// zai-b36: a stopped train is also shown as an overtake wait
// ([[...]]) when another train in the same direction has an
// earlier countdown at that station (zIsCountdownOvertake) — e.g.
// a semi-express held at Sanjo while an express behind it is due
// to leave Sanjo sooner. Covers overtakers that stop at the
// station, which the passing-train check cannot see.
// zai-b39: tap must refresh the header too. b38's Enter branch
// called zRender() only, but the mode tail (単/注/省/全) lives in
// the header, which only zApplyHead() rebuilds — so after a tap
// the header kept showing the previous mode. Enter now calls
// zApplyHead() before zRender(), like the 10 s clock tick does.
// zai-b38: tap/back split, at the user's request (2026-11-14,
// once the radar work proved BACK reaches the page and can be
// consumed). Until b37 a tap (Enter) did everything at once:
// while auto-reload was active it reloaded, reset the window
// AND cycled the display mode; while inactive it reloaded
// only. Now: Enter cycles the display mode ONLY (no reload,
// no window reset), and BACK is the reload key — refetch +
// restart the auto-reload window, mode untouched. A second
// BACK within 3 s is left unconsumed so the OS exit sequence
// still works (the radar rdr-b9 pattern).
// zai-b37: the service-date boundary moves from 03:00 to 05:00.
// A week of overnight probing (2026-11-02..11-10) found Keihan's
// served files actually flip to the new service day at
// 04:20-04:35, about 1.5 hours after the old boundary, so between
// 03:00 and the flip the cache key and day type were judged on
// the new calendar day while the files still carried the previous
// service day. 05:00 sits after every observed flip and just
// before the first departure (05:01), so the only misjudged
// window left is the few minutes between the flip and 05:00,
// when nothing is running yet.
const STATIONS = [
  ['出町柳', 42], ['神宮丸太町', 41], ['三条', 40], ['祇園四条', 39],
  ['清水五条', 38], ['七条', 37], ['東福寺', 36], ['鳥羽街道', 35],
  ['伏見稲荷', 34], ['龍谷大前深草', 33], ['藤森', 32], ['墨染', 31],
  ['丹波橋', 30], ['伏見桃山', 29], ['中書島', 28], ['淀', 27],
  ['石清水八幡宮', 26], ['橋本', 25], ['樟葉', 24], ['牧野', 23],
  ['御殿山', 22], ['枚方市', 21], ['枚方公園', 20], ['光善寺', 19],
  ['香里園', 18], ['寝屋川市', 17], ['萱島', 16], ['大和田', 15],
  ['古川橋', 14], ['門真市', 13], ['西三荘', 12], ['守口市', 11],
  ['土居', 10], ['滝井', 9], ['千林', 8], ['森小路', 7],
  ['関目', 6], ['野江', 5], ['京橋', 4], ['天満橋', 3],
  ['北浜', 2], ['淀屋橋', 1]
];
// Station coordinates (WGS84), aligned with STATIONS. Source: OpenStreetMap.
const COORDS = [
  [35.03027, 135.77268], [35.01867, 135.77224], [35.00902, 135.77233],
  [35.00323, 135.77193], [34.99561, 135.76845], [34.98907, 135.76791],
  [34.98126, 135.77002], [34.97349, 135.77004], [34.96889, 135.76926],
  [34.96436, 135.77010], [34.95681, 135.77021], [34.94803, 135.76902],
  [34.93891, 135.76540], [34.93281, 135.76437], [34.92672, 135.76017],
  [34.90651, 135.72118], [34.88463, 135.70007], [34.88175, 135.68404],
  [34.86195, 135.67536], [34.84385, 135.66559], [34.82917, 135.65395],
  [34.81614, 135.64872], [34.81140, 135.63939], [34.79787, 135.63020],
  [34.78476, 135.63099], [34.76407, 135.62084], [34.74735, 135.61083],
  [34.74301, 135.60286], [34.74007, 135.59166], [34.73806, 135.58291],
  [34.73734, 135.57566], [34.73530, 135.56520], [34.73071, 135.55992],
  [34.72761, 135.55727], [34.72431, 135.55501], [34.71938, 135.55163],
  [34.71250, 135.54693], [34.70712, 135.54326], [34.69699, 135.53217],
  [34.69033, 135.51642], [34.69150, 135.50758], [34.69250, 135.50129]
];
// Stations where a stopped train can be overtaken (refuge/passing
// facilities). 'up' = up direction only (Iwashimizu-Hachimangu).
const OVERTAKE = {
  '三条': 'both', '龍谷大前深草': 'both', '丹波橋': 'both', '淀': 'both',
  '樟葉': 'both', '枚方市': 'both', '香里園': 'both', '萱島': 'both',
  '守口市': 'both', '京橋': 'both', '石清水八幡宮': 'up'
};
const URL_POS = 'https://www.keihan.co.jp/zaisen-up/trainPositionList.json';
const URL_TT = 'https://www.keihan.co.jp/zaisen-up/startTimeList.json';
// Auto-reload runs every 90 seconds for 10 minutes. The official JSON is
// regenerated roughly once a minute (measured gaps of 60-71 s, not
// published), so 90 s stays clear of hammering it while missing little.
const RELOAD_MS = 90 * 1000;
const RETRY_MS = 10 * 1000;
const RETRY_FIRST_MS = 2 * 1000;
const RELOAD_WINDOW_MS = 10 * 60 * 1000;
const RELOAD_MARKS = ['①', '②', '③', '④', '⑤', '⑥', '⑦', '⑧', '⑨', '⑩'];
// Abbreviations for the next-trains display on each station line,
// grouped by direction (zai-b27), e.g. "清水五条↑準出1:準出3↓急淀3:準中8"
// (toward Demachiyanagi: semi-expresses in 1 and 3 min; the other way:
// an express for Yodoyabashi in 3 min, a semi-express in 8 min).
const TYPE_AB = {
  '普通': '普', '準急': '準', '急行': '急', '特急': '特',
  '快速急行': '快', '区間急行': '区', '通勤準急': '通',
  '通勤快急': '通', '快速特急': '快', 'ライナー': 'ラ'
};
const DEST_AB = {
  '淀屋橋': '屋', '出町柳': '出', '中之島': '中', '樟葉': '樟',
  '枚方市': '枚', '三条': '三', '丹波橋': '丹', '中書島': '書',
  '宇治': '宇', '私市': '私', '交野市': '交', '寝屋川市': '寝',
  '萱島': '萱', '守口市': '守', '京橋': '京', '天満橋': '天',
  '淀': '淀', '石清水八幡宮': '八', '伏見桃山': '桃', '墨染': '墨',
  '藤森': '藤', '龍谷大前深草': '龍', '伏見稲荷': '稲',
  '東福寺': '東', '七条': '七', '清水五条': '清', '祇園四条': '祇',
  '神宮丸太町': '神'
};
// Train-type table (zai-b24), generated from Keihan's official
// all-trains timetable PDFs (tools/type-table/build_table.py).
// W/H map "dir|dest|stopPattern" to a type abbreviation for the
// weekday / holiday diagrams; T disambiguates the few stop patterns
// shared by two types (Liner vs Limited Express, whose stop sets are
// identical) by Kitahama departure time ("H:MM", no leading zero).
const TYPE_TABLE = {"W":{"up|出町柳|SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS..":"普","up|出町柳|SSS.......................................":"普","up|出町柳|SSSSSSSSSSSSSSSS..........................":"普","up|出町柳|SSSSSSSSSSSSSSSSSSSSSSSSSS................":"普","up|出町柳|SSSSSS..S...S.SS..........................":"急","up|出町柳|SSSSSS..S...S.S.S.S..SS.SS................":"急","up|樟葉|..................SSSSSSSSSSSSSSSSSSSSSSSS":"普","up|出町柳|SSSSSS..S...S.S.S.S..SS.SS.....S......SSSS":"急","up|出町柳|SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS":"普","up|出町柳|SSSSSSSSSSSSSSSSSSSSSSSSSSS....S......SSSS":"準","up|萱島|..........................SSSSSSSSSSSSSS..":"普","up|樟葉|..................SSSSSSSSSSSSSS......SSSS":"区","up|出町柳|S.SS.S......S.S...S..S..SS.....S......SSSS":"快","up|枚方市|.....................SSSSSSSSSSSSSSSSSSS..":"普","up|出町柳|SSSSSSSSSSSSSSSSSSS.......................":"普","up|樟葉|..................SSSSSSSSSSSSSSSSSSSSSS..":"普","up|樟葉|..................SSSSSSSSS....S......SSSS":"準","up|香里園|........................SSSSSSSS......SS..":"区","up|萱島|..........................SSSSSSSSSSSSSSSS":"普","up|枚方市|.....................SSSSSS....S......SSSS":"準","up|萱島|..........................SSSSSS......SSSS":"区","up|樟葉|..................S..S..SS.....S......SSSS":"快","up|萱島|..........................SSSSSS......SS..":"区","up|枚方市|.....................SSSSSSSSSSS......SSSS":"区","up|枚方市|.....................S..SS.....S......SSSS":"快","up|枚方市|.....................SSSSSSSSSSS......SS..":"区","up|出町柳|S.SS.S................................SSSS":"快","up|淀|...............SSSSSSSSSSSSSSSSSSSSSSSSS..":"普","up|三条|..SSSSSSSSSSSSSS..........................":"普","up|三条|..SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS..":"普","up|淀|...............SSSSSSSSSSSS....S......SSSS":"準","up|枚方市|.....................SSSSSS....S......SS..":"準","up|枚方市|.....................SS.SS.....S......SSSS":"急","up|出町柳|SSSSSSSSSSSSSSSSSSSSSSSSSSS....S......SS..":"準","up|枚方市|.....................S..SS.....S......SS..":"快","up|三条|..SS.S......S.S...S..S................SSSS":"特","up|三条|..SSSSSSSSSSSSSSSSSSSSSSSSS....S......SSSS":"準","down|淀屋橋|..........................SSSSSSSSSSSSSSSS":"普","down|中之島|..........................SSSSSS......SS..":"区","down|中之島|..........................SSSSSSSSSSSSSS..":"普","down|淀屋橋|..................SSSSSSSSS....S......SSSS":"準","down|淀屋橋|..........................SSSSSS......SSSS":"区","down|淀屋橋|...............SSSSSSSSSSSS....S......SSSS":"準","down|淀屋橋|..................SSSSSSSSSSSSSS......SSSS":"区","down|淀屋橋|..................S..SS.SS.....S......SSSS":"急","down|淀屋橋|SSSSSSSSSSSSSSSSSSSSSSSSSSS....S......SSSS":"準","down|淀|SSSSSSSSSSSSSSSS..........................":"普","down|三条|SSS.......................................":"普","down|淀屋橋|.....................SSSSSS....S......SSSS":"準","down|淀屋橋|.....................S................SSSS":"特","down|淀屋橋|.....................SSSSSSSSSSSSSSSSSSSSS":"普","down|淀屋橋|..SSSSSSSSSSSSSSSSSSSSSSSSS....S......SSSS":"準","down|淀屋橋|SSSSSS..S...S.S.S.S..SS.SS.....S......SSSS":"急","down|樟葉|SSSSSSSSSSSSSSSSSSS.......................":"普","down|淀屋橋|...............SS.S..SS.SS.....S......SSSS":"急","down|淀屋橋|.....................S..SS............SSSS":"通","down|中之島|.....................SSSSSSSSSSSSSSSSSSS..":"普","down|淀屋橋|..................SSSSSSSSS...........SSSS":"通","down|淀屋橋|S.SS.S......S.S...S..S..SS............SSSS":"通","down|中之島|.....................SSSSSSSSSSS......SS..":"区","down|淀屋橋|..................SSSSSSSSSSSSSSSSSSSSSSSS":"普","down|淀屋橋|SSSSSSSSSSSSSSSSSSSSSSSSSSS...........SSSS":"通","down|淀屋橋|.....................SSSSSS...........SSSS":"通","down|淀屋橋|SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS":"普","down|中之島|.....................SSSSSS...........SS..":"通","down|中之島|S.SS.S......S.S...S..S..SS............SS..":"通","down|中之島|..................SSSSSSSSS....S......SS..":"準","down|淀屋橋|.....................SSSSSSSSSSS......SSSS":"区","down|淀屋橋|..................S..S..SS.....S......SSSS":"快","down|淀屋橋|.....................S..SS.....S......SSSS":"快","down|中之島|SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS..":"普","down|淀屋橋|S.SS.S......S.S...S..S..SS.....S......SSSS":"快","down|淀屋橋|..................S..S................SSSS":"特","down|中之島|...............SSSSSSSSSSSSSSSSSSSSSSSSS..":"普","down|枚方市|SSSSSSSSSSSSSSSSSSSSSS....................":"普","down|中之島|SSSSSSSSSSSSSSSSSSSSSSSSSSS....S......SS..":"準","down|樟葉|..SSSSSSSSSSSSSSSSS.......................":"普","down|枚方市|SSSSSS..S...S.S.S.S..S....................":"急","down|中之島|..SSSSSSSSSSSSSSSSSSSSSSSSS....S......SS..":"準","down|中之島|..................S..S..SS.....S......SS..":"快","down|淀屋橋|S.SS.S................................SSSS":"快","down|樟葉|SSSSSS..S...S.S.S.S.......................":"急","down|中之島|..SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS..":"普","down|淀|SSSSSS..S...S.SS..........................":"急","down|淀|..SSSS..S...S.SS..........................":"急","down|守口市|SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS..........":"普","down|寝屋川市|SSSSSSSSSSSSSSSSSSSSSSSSSS................":"普","down|寝屋川市|SSSSSS..S...S.S.S.S..SS.SS................":"急"},"H":{"up|出町柳|SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS..":"普","up|出町柳|SSS.......................................":"普","up|出町柳|SSSSSSSSSSSSSSSS..........................":"普","up|出町柳|SSSSSSSSSSSSSSSSSSSSSSSSSS................":"普","up|出町柳|SSSSSS..S...S.SS..........................":"急","up|出町柳|SSSSSS..S...S.S.S.S..SS.SS................":"急","up|出町柳|SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS":"普","up|出町柳|SSSSSS..S...S.S.S.S..SS.SS.....S......SSSS":"急","up|萱島|..........................SSSSSS......SSSS":"区","up|萱島|..........................SSSSSSSSSSSSSS..":"普","up|出町柳|SSSSSSSSSSSSSSSSSSSSSSSSSSS....S......SSSS":"準","up|樟葉|..................S..SS.SS.....S......SSSS":"急","up|枚方市|.....................S..SS.....S......SSSS":"快","up|萱島|..........................SSSSSS......SS..":"区","up|出町柳|S.SS.S................................SSSS":"快","up|三条|..SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS":"普","up|淀|...............SS.S..SS.SS.....S......SSSS":"急","up|三条|..SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS..":"普","up|三条|..SSSSSSSSSSSSSSSSSSSSSSSSS....S......SSSS":"準","up|樟葉|..................SSSSSSSSSSSSSSSSSSSSSS..":"普","up|出町柳|SSSSSSSSSSSSSSSSSSS.......................":"普","up|樟葉|..................S..S..SS.....S......SSSS":"快","up|樟葉|..................SSSSSSSSS....S......SSSS":"準","up|樟葉|..................SSSSSSSSSSSSSS......SSSS":"区","up|出町柳|S.SS.S......S.S...S..S..SS.....S......SSSS":"快","up|枚方市|.....................SSSSSS....S......SSSS":"準","up|淀|...............SSSSSSSSSSSS....S......SSSS":"準","up|萱島|..........................SSSSSSSSSSSSSSSS":"普","up|淀|...............SSSSSSSSSSSSSSSSSSSSSSSSS..":"普","up|三条|..SS.S......S.S...S..S................SSSS":"特","up|枚方市|.....................SSSSSSSSSSSSSSSSSSS..":"普","down|淀屋橋|..........................SSSSSSSSSSSSSSSS":"普","down|中之島|..........................SSSSSS......SS..":"区","down|中之島|..........................SSSSSSSSSSSSSS..":"普","down|淀屋橋|..................SSSSSSSSS....S......SSSS":"準","down|淀屋橋|..........................SSSSSS......SSSS":"区","down|淀屋橋|...............SSSSSSSSSSSS....S......SSSS":"準","down|淀屋橋|SSSSSSSSSSSSSSSSSSSSSSSSSSS....S......SSSS":"準","down|淀屋橋|.....................SSSSSS....S......SSSS":"準","down|中之島|..................SSSSSSSSSSSSSSSSSSSSSS..":"普","down|中之島|SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS..":"普","down|三条|SSS.......................................":"普","down|淀屋橋|...............SS.S..SS.SS.....S......SSSS":"急","down|中之島|..SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS..":"普","down|淀屋橋|SSSSSS..S...S.S.S.S..SS.SS.....S......SSSS":"急","down|淀屋橋|SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS":"普","down|中之島|..................SSSSSSSSSSSSSS......SS..":"区","down|淀屋橋|..................S..S..SS.....S......SSSS":"快","down|中之島|...............SSSSSSSSSSSSSSSSSSSSSSSSS..":"普","down|中之島|..................S..S..SS.....S......SS..":"快","down|淀屋橋|S.SS.S......S.S...S..S..SS.....S......SSSS":"快","down|中之島|.....................SSSSSSSSSSSSSSSSSSS..":"普","down|淀|SSSSSSSSSSSSSSSS..........................":"普","down|中之島|.....................SSSSSSSSSSS......SS..":"区","down|淀屋橋|.....................S..SS.....S......SSSS":"快","down|淀|..SSSSSSSSSSSSSS..........................":"普","down|樟葉|..SSSSSSSSSSSSSSSSS.......................":"普","down|淀屋橋|..SSSSSSSSSSSSSSSSSSSSSSSSS....S......SSSS":"準","down|淀屋橋|S.SS.S................................SSSS":"快","down|淀|SSSSSS..S...S.SS..........................":"急","down|守口市|SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS..........":"普","down|寝屋川市|SSSSSSSSSSSSSSSSSSSSSSSSSS................":"普","down|寝屋川市|SSSSSS..S...S.S.S.S..SS.SS................":"急"},"T":{"down|淀屋橋|..................S..S..SS............SSSS":{"7:20":"ラ","7:31":"ラ","7:56":"通","8:12":"通","8:22":"ラ","8:32":"通","8:52":"ラ"},"down|淀屋橋|S.SS.S......S.S...S..S................SSSS":{"7:00":"特","7:13":"特","7:23":"特","7:37":"特","7:50":"特","8:02":"特","8:15":"特","8:28":"特","8:35":"特","8:41":"ラ","8:47":"特","8:55":"特","9:06":"特","9:15":"特","9:25":"特","9:34":"特","9:53":"特","10:11":"特","10:29":"特","10:42":"特","10:53":"特","11:05":"特","11:17":"特","11:29":"特","11:41":"特","11:53":"特","12:05":"特","12:17":"特","12:29":"特","12:41":"特","12:53":"特","13:05":"特","13:17":"特","13:29":"特","13:41":"特","13:53":"特","14:05":"特","14:17":"特","14:29":"特","14:41":"特","14:53":"特","15:05":"特","15:17":"特","15:29":"特","15:42":"特","15:54":"特","16:06":"特","16:18":"特","16:29":"特","16:41":"特","16:52":"特","17:04":"特","17:16":"特","17:29":"特","17:39":"特","17:53":"特","18:05":"特","18:17":"特","18:30":"特","18:54":"特","19:05":"ラ","19:07":"特","19:17":"特","19:29":"特","19:41":"特","19:51":"特","20:04":"特","20:14":"特","20:27":"特","20:40":"特","20:51":"特","21:03":"特","21:14":"特","21:27":"特","21:39":"特","21:51":"特","22:04":"特","22:18":"特","22:30":"特","22:43":"特","22:56":"特","23:14":"特","23:31":"特","7:01":"特","7:35":"特","7:48":"特","8:40":"特","8:51":"特","9:02":"特","9:16":"特","9:26":"特","9:39":"特","10:05":"特","10:16":"特","10:27":"特","10:40":"特","10:54":"特","13:28":"特","15:41":"特","15:53":"特","16:05":"特","16:17":"特","16:40":"特","16:51":"特","17:05":"特","17:28":"特","17:42":"特","18:04":"特","18:16":"特","18:41":"特","18:52":"特","19:06":"特","19:28":"特","19:54":"特","20:06":"特","20:17":"特","20:30":"特","20:53":"特","21:07":"特","21:21":"特","21:37":"特","21:52":"特","22:07":"特","22:23":"特","22:38":"特","22:54":"特","23:12":"特","23:30":"特","23:49":"特"},"down|淀屋橋|..SS.S......S.S...S..S................SSSS":{"6:29":"特","7:59":"ラ"},"up|出町柳|S.SS.S......S.S...S..S................SSSS":{"6:09":"特","6:39":"特","6:51":"特","7:01":"特","7:14":"特","7:22":"特","7:29":"特","7:39":"特","7:49":"特","7:58":"特","8:06":"特","8:21":"特","8:34":"特","8:48":"特","9:02":"特","9:24":"特","9:35":"特","9:46":"特","10:01":"特","10:12":"特","10:24":"特","10:37":"特","10:49":"特","11:01":"特","11:13":"特","11:25":"特","11:37":"特","11:49":"特","12:01":"特","12:13":"特","12:25":"特","12:37":"特","12:49":"特","13:01":"特","13:13":"特","13:25":"特","13:37":"特","13:49":"特","14:01":"特","14:13":"特","14:25":"特","14:37":"特","14:49":"特","15:01":"特","15:13":"特","15:25":"特","15:37":"特","15:49":"特","16:02":"特","16:13":"特","16:25":"特","16:37":"特","16:49":"特","17:02":"特","17:13":"特","17:24":"特","17:35":"特","17:37":"ラ","17:48":"特","17:59":"特","18:02":"ラ","18:15":"特","18:27":"特","18:36":"特","18:49":"特","19:01":"特","19:03":"ラ","19:14":"特","19:23":"特","19:26":"ラ","19:38":"特","19:51":"特","20:15":"特","20:27":"特","20:38":"特","21:03":"特","21:15":"特","21:27":"特","21:39":"特","21:51":"特","22:03":"特","22:16":"特","22:31":"特","22:52":"特","23:11":"特","6:16":"特","6:30":"特","6:46":"特","7:02":"特","7:13":"特","7:24":"特","7:36":"特","8:03":"特","8:14":"特","8:26":"特","8:38":"特","8:50":"特","9:03":"特","9:14":"特","9:25":"特","9:37":"特","9:49":"特","10:03":"特","10:14":"特","10:26":"特","10:38":"特","11:03":"特","16:01":"特","17:01":"特","17:14":"特","17:25":"特","17:38":"特","17:50":"特","18:01":"特","18:13":"特","18:25":"特","19:25":"特","19:37":"特","19:49":"特","20:16":"特","20:31":"特","21:02":"特","21:16":"特","21:31":"特","21:46":"特","22:01":"特"}},"meta":{"diagram":"2026-08-24","source":"keihan time01-1..4.pdf"}};
const STATION_IDX = {};
for (let si = 0; si < STATIONS.length; si++) STATION_IDX[STATIONS[si][0]] = si;

function inflateZlib(u8, expectedLen) {
  try {
    let bp = 0;
    let bitbuf = 0, bitcnt = 0;
    function bits(n) {
      while (bitcnt < n) {
        if (bp >= u8.length) throw new Error('eof');
        bitbuf |= u8[bp++] << bitcnt;
        bitcnt += 8;
      }
      const v = bitbuf & ((1 << n) - 1);
      bitbuf >>= n; bitcnt -= n;
      return v;
    }
    function build(lengths) {
      const max = 15;
      const count = new Array(max + 1).fill(0);
      for (let i = 0; i < lengths.length; i++) count[lengths[i]]++;
      if (count[0] === lengths.length) return null;
      const offs = new Array(max + 1).fill(0);
      for (let i = 1; i < max; i++) offs[i + 1] = offs[i] + count[i];
      const symbol = new Array(lengths.length);
      for (let i = 0; i < lengths.length; i++)
        if (lengths[i] !== 0) symbol[offs[lengths[i]]++] = i;
      return { count, symbol };
    }
    function decode(tab) {
      let code = 0, first = 0, index = 0;
      for (let len = 1; len <= 15; len++) {
        code |= bits(1);
        const cnt = tab.count[len];
        if (code - first < cnt) return tab.symbol[index + (code - first)];
        index += cnt; first = (first + cnt) << 1; code <<= 1;
      }
      throw new Error('bad code');
    }
    const LBASE = [3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258];
    const LEXT  = [0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0];
    const DBASE = [1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577];
    const DEXT  = [0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13];
    function inflateBlock(out, op, litTab, dstTab) {
      for (;;) {
        const sym = decode(litTab);
        if (sym < 256) { out[op++] = sym; continue; }
        if (sym === 256) return op;
        const li = sym - 257;
        if (li >= 29) throw new Error('bad len sym');
        const len = LBASE[li] + bits(LEXT[li]);
        const dsym = decode(dstTab);
        if (dsym >= 30) throw new Error('bad dist sym');
        const dist = DBASE[dsym] + bits(DEXT[dsym]);
        if (dist > op) throw new Error('dist too far');
        for (let i = 0; i < len; i++) { out[op] = out[op - dist]; op++; }
      }
    }
    if (u8.length < 2) return null;
    if ((u8[0] & 0x0f) !== 8) return null;
    bp = 2; bitbuf = 0; bitcnt = 0;
    const out = new Uint8Array(expectedLen);
    let op = 0;
    let last = 0;
    do {
      last = bits(1);
      const type = bits(2);
      if (type === 0) {
        bitbuf = 0; bitcnt = 0;
        if (bp + 4 > u8.length) throw new Error('eof');
        const len = u8[bp] | (u8[bp + 1] << 8);
        bp += 4;
        for (let i = 0; i < len; i++) out[op++] = u8[bp++];
      } else {
        let litTab, dstTab;
        if (type === 1) {
          const ll = new Array(288), dd = new Array(32);
          for (let i = 0; i < 144; i++) ll[i] = 8;
          for (let i = 144; i < 256; i++) ll[i] = 9;
          for (let i = 256; i < 280; i++) ll[i] = 7;
          for (let i = 280; i < 288; i++) ll[i] = 8;
          for (let i = 0; i < 32; i++) dd[i] = 5;
          litTab = build(ll); dstTab = build(dd);
        } else if (type === 2) {
          const hlit = bits(5) + 257, hdist = bits(5) + 1, hclen = bits(4) + 4;
          const ORDER = [16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15];
          const cl = new Array(19).fill(0);
          for (let i = 0; i < hclen; i++) cl[ORDER[i]] = bits(3);
          const clTab = build(cl);
          if (!clTab) throw new Error('bad cl');
          const lens = new Array(hlit + hdist).fill(0);
          let i = 0;
          while (i < hlit + hdist) {
            const s = decode(clTab);
            if (s < 16) { lens[i++] = s; continue; }
            if (s === 16) {
              if (i === 0) throw new Error('rep at 0');
              const prev = lens[i - 1];
              let rep = 3 + bits(2);
              while (rep-- > 0) lens[i++] = prev;
            } else if (s === 17) {
              let rep = 3 + bits(3);
              while (rep-- > 0) lens[i++] = 0;
            } else {
              let rep = 11 + bits(7);
              while (rep-- > 0) lens[i++] = 0;
            }
          }
          if (lens[256] === 0) throw new Error('no end code');
          litTab = build(lens.slice(0, hlit));
          dstTab = build(lens.slice(hlit));
          if (!litTab || !dstTab) throw new Error('bad tables');
        } else {
          throw new Error('bad btype');
        }
        op = inflateBlock(out, op, litTab, dstTab);
      }
    } while (!last);
    if (op !== expectedLen) return null;
    return out;
  } catch (e) {
    return null;
  }
}

export default {
  data: {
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

  zTrains: [],
  zTt: null,
  zTtLastTry: 0,
  zPosAt: 0,
  zHeadBase: '在線 読込中...',
  zReloadUntil: 0,
  zReloadTimer: null,
  zRetryTimer: null,
  _failStreak: 0,
  zClockTimer: null,
  zDelay: {},
  zPosByWdf: {},
  // Display mode: 'single' (centred station + nearest stopping
  // train per direction), 'focus' (trains stopping at the centred
  // station only), 'omit' (unfiltered, empty stations hidden), or
  // 'all'. The agent starts in single mode; Enter cycles
  // single -> focus -> omit -> all -> single (see onKeyUp).
  zMode: 'single',
  zLastOkHm: '',
  zNowMin: -1,
  zElapsedSec: 0,
  zOnLoad() {
    this.zProbeLocation();
    this.zStartAutoReload();
    this.zFetchData();
    // Recompute the "minutes left" displays every 10 seconds (no fetch).
    // The tick count also advances the anchored display clock.
    if (typeof setInterval !== 'undefined') {
      this.zClockTimer = setInterval(() => {
        this.zElapsedSec += 10;
        this.zApplyHead();
        this.zRender();
      }, 10000);
    }
  },
  zOnUnload() {
    this.zStopAutoReload();
    if (this.zClockTimer != null && typeof clearInterval !== 'undefined') {
      clearInterval(this.zClockTimer);
    }
    this.zClockTimer = null;
  },
  // Auto-reload: refetch positions every 90 seconds for 10 minutes after
  // the page is shown (or after Enter is pressed). While active, the
  // header carries a circled-number countdown of the remaining reload
  // slots (e.g. ⑦ at the start with a 90-second interval).
  zAutoActive() {
    return this.zReloadUntil && Date.now() < this.zReloadUntil;
  },
  zApplyHead() {
    let mark = '';
    if (this.zAutoActive()) {
      let n = Math.ceil((this.zReloadUntil - Date.now()) / RELOAD_MS);
      if (n < 1) n = 1;
      if (n > 10) n = 10;
      mark = RELOAD_MARKS[n - 1];
    }
    const modeMark = this.zMode === 'focus' ? ' 注' : this.zMode === 'omit' ? ' 省' : this.zMode === 'all' ? ' 全' : ' 単';
    this.zHeadText = mark + this.zHeadBase + modeMark + (this.zTypeWarn ? ' ⚠種別表' : '');
    this.zClockText = this.zClockStr();
    this.syncDisplay();
  },
  // Current time (HH:MM) for the footer's left end, from the same
  // anchored clock as the next-trains math.
  zClockStr() {
    const m = Math.floor(this.zNowMinutes());
    const hh = Math.floor(m / 60) % 24;
    const mm = m % 60;
    return (hh < 10 ? '0' : '') + hh + ':' + (mm < 10 ? '0' : '') + mm;
  },
  zStartAutoReload() {
    this.zReloadUntil = Date.now() + RELOAD_WINDOW_MS;
    if (this.zReloadTimer == null && typeof setInterval !== 'undefined') {
      this.zReloadTimer = setInterval(() => this.zOnReloadTick(), RELOAD_MS);
    }
    this.zApplyHead();
  },
  zStopAutoReload() {
    if (this.zReloadTimer != null && typeof clearInterval !== 'undefined') {
      clearInterval(this.zReloadTimer);
    }
    this.zReloadTimer = null;
    this.zClearRetry();
  },
  // (zai-b35) Failure retry: one extra reload after a failed
  // load. The retry chains while loads keep failing (each
  // failure schedules the next one) and is cancelled by the
  // next success or when the auto-reload window ends. A
  // failure replaces a still-pending retry rather than
  // dropping its own. (zai-b45) Pacing: the first retry of
  // a failure streak fires after RETRY_FIRST_MS (2 s);
  // chained retries use RETRY_MS (10 s). zClearRetry resets
  // the streak, so zScheduleRetry clears its pending timer
  // inline instead of routing through zClearRetry.
  zScheduleRetry() {
    if (!this.zAutoActive()) return;
    if (typeof setTimeout === 'undefined') return;
    const delay = this._failStreak > 0 ? RETRY_MS : RETRY_FIRST_MS;
    this._failStreak++;
    if (this.zRetryTimer != null && typeof clearTimeout !== 'undefined') {
      clearTimeout(this.zRetryTimer);
    }
    this.zRetryTimer = setTimeout(() => {
      this.zRetryTimer = null;
      if (this.zAutoActive()) this.zFetchData();
    }, delay);
  },
  zClearRetry() {
    if (this.zRetryTimer != null && typeof clearTimeout !== 'undefined') {
      clearTimeout(this.zRetryTimer);
    }
    this.zRetryTimer = null;
    this._failStreak = 0;
  },
  zNoteFetchFailure() {
    this.zFailHead();
    this.zScheduleRetry();
  },
  zOnReloadTick() {
    if (!this.zAutoActive()) {
      this.zStopAutoReload();
      this.zApplyHead();
      return;
    }
    this.zFetchData();
  },
  zProbeLocation(recenter) {
    const apply = (lat, lon) => {
      const idx = this.zNearestStation(lat, lon);
      this.zFootText = 'loc OK ' + STATIONS[idx][0] + ' ' + lat.toFixed(3) + ',' + lon.toFixed(3); this.syncDisplay();
      // Centre on the nearest station, unless the user has
      // already scrolled away from the initial view. A BACK
      // reload passes recenter=true (zai-b44): then a changed
      // nearest station recentres even after manual scrolling,
      // and the manual-scroll state resets — the view is
      // location-anchored again.
      if ((recenter || !this.zUserMoved) && idx !== this.zCenter) {
        if (recenter) this.zUserMoved = false;
        this.zCenter = idx;
        this.zRender();
      }
    };
    try {
      // The real glasses expose location only via navigator.geolocation
      // (verified on-device with the kensho probe, vrf-b2: wx.getLocation
      // and friends do not exist; geolocation returned a real fix).
      if (typeof navigator !== 'undefined' && navigator.geolocation &&
          typeof navigator.geolocation.getCurrentPosition === 'function') {
        let answered = false;
        navigator.geolocation.getCurrentPosition(
          (p) => {
            answered = true;
            if (p && p.coords) apply(p.coords.latitude, p.coords.longitude);
          },
          () => {
            if (!answered) { answered = true; this.zFootText = 'loc NG'; this.syncDisplay(); }
          },
          { timeout: 8000 }
        );
        setTimeout(() => {
          if (!answered) { answered = true; this.zFootText = 'loc NG'; this.syncDisplay(); }
        }, 9000);
        return;
      }
      if (typeof wx !== 'undefined' && wx.getLocation) {
        wx.getLocation({
          type: 'wgs84',
          success: (r) => apply(r.latitude, r.longitude),
          fail: () => { this.zFootText = 'loc NG'; this.syncDisplay(); }
        });
      } else {
        this.zFootText = 'loc n/a'; this.syncDisplay();
      }
    } catch (e) {
      this.zFootText = 'loc err'; this.syncDisplay();
    }
  },
  zNearestStation(lat, lon) {
    let best = 0;
    let bestD = Infinity;
    for (let i = 0; i < COORDS.length; i++) {
      const dLa = lat - COORDS[i][0];
      const dLo = (lon - COORDS[i][1]) * 0.82;
      const d = dLa * dLa + dLo * dLo;
      if (d < bestD) { bestD = d; best = i; }
    }
    return best;
  },
  zParseTrain(o) {
    const row = parseInt(o.locationRow, 10);
    // Rows 1..124 are the main line (Yodoyabashi is row 124). Rows
    // past 124 exist only on the Nakanoshima branch, whose grid
    // overlaps the Kitahama / Yodoyabashi blocks; zParsedTrains
    // decides what to do with them (zai-b33).
    if (isNaN(row) || row < 1 || row > 140) return null;
    const info = (o.trainInfoObjects && o.trainInfoObjects[0]) || {};
    return {
      row: row,
      off: (row - 1) % 3,
      seg: Math.floor((row - 1) / 3),
      dir: o.trainDirection === '0' ? '0' : '1',
      wdf: String(info.wdfBlockNo || ''),
      info: info,
      delay: o.delay || ''
    };
  },
  // True when the train runs via the Nakanoshima line: its
  // timetable entry names a branch station and never Kitahama.
  zIsNakanoshima(wdf) {
    if (!this.zTt) return false;
    const e = this.zTt[wdf];
    if (!e) return false;
    if (e['北浜'] !== undefined) return false;
    return e['中之島'] !== undefined || e['渡辺橋'] !== undefined ||
           e['なにわ橋'] !== undefined || e['大江橋'] !== undefined;
  },
  zParsedTrains() {
    const out = [];
    for (const o of this.zTrains) {
      const t = this.zParseTrain(o);
      if (!t) continue;
      if (t.row >= 121) {
        // (zai-b33) In the Kitahama (121-123) / Yodoyabashi (124)
        // block rows — and beyond them, up the branch — a
        // Nakanoshima-line train is really on the branch, before
        // or just past Temmabashi. Attribute it to Temmabashi's
        // block (in the section on the Yodoyabashi side) so it is
        // neither shown at, nor stop-filtered by, Kitahama /
        // Yodoyabashi, whose names its timetable does not carry.
        // Its row is kept for nearest-train ordering. Anything
        // else in rows past the terminus is dropped, as before.
        if (!this.zIsNakanoshima(t.wdf)) { if (t.row > 124) continue; }
        else { t.seg = 39; t.off = 2; }
      }
      out.push(t);
    }
    out.sort((a, b) => a.row - b.row);
    return out;
  },
  // true = stops at the station, false = passes, null = timetable unknown.
  // Values are either raw departure times ('99:99' = pass) from a fresh
  // fetch, or the pruned cache form ('1' = stop, '0' = pass).
  zStopsAt(wdf, stationName) {
    if (!this.zTt) return null;
    const entry = this.zTt[wdf];
    if (!entry) return null;
    const v = entry[stationName];
    if (v === undefined) return false;
    if (v === '99:99' || v === '0') return false;
    return true;
  },
  // Is stopped train A (at station S, row = firstRow of S) being held for a
  // following train that will pass S without stopping?
  zIsOvertakeWait(a, all) {
    if (!this.zTt) return false;
    const sName = STATIONS[a.seg][0];
    const cap = OVERTAKE[sName];
    if (!cap) return false;
    if (cap === 'up' && a.dir !== '0') return false;
    if (this.zStopsAt(a.wdf, sName) !== true) return false;
    // rows of the section immediately behind S (between the previous
    // station and S): down trains come from smaller rows, up from larger.
    let behind;
    if (a.dir === '1') behind = { lo: a.row - 2, hi: a.row - 1 };
    else behind = { lo: a.row + 4, hi: a.row + 5 };
    for (const b of all) {
      if (b === a || b.dir !== a.dir) continue;
      if (b.row < behind.lo || b.row > behind.hi) continue;
      if (this.zStopsAt(b.wdf, sName) === false) return true;
    }
    return false;
  },
  // (zai-b36) User rule: a stopped train is also an overtake wait
  // when another train in the SAME direction has an earlier
  // countdown at this station — e.g. a semi-express held at Sanjo
  // while an express behind it is due to leave Sanjo sooner.
  // Timetable-based (the same delay-adjusted departure diffs as
  // zNextTrainsText), so it also covers overtakers that stop here,
  // which zIsOvertakeWait (passing trains only) cannot see.
  // Skipped at the train's origin terminus, where an earlier
  // departure is just another service leaving first.
  zIsCountdownOvertake(a) {
    if (!this.zTt) return false;
    if (a.dir === '1' && a.seg === 0) return false;
    if (a.dir === '0' && a.seg === STATIONS.length - 1) return false;
    const sName = STATIONS[a.seg][0];
    const nowMin = this.zNowMinutes();
    // Delay-adjusted minutes until wdf's departure from this
    // station, or null when it does not depart here (passes,
    // originates, terminates, or no timetable entry).
    const diffOf = (wdf) => {
      const e = this.zTt[wdf];
      if (!e) return null;
      const dep = e[sName];
      if (!dep || dep === '99:99' || dep === '-') return null;
      const destName = e['__dest'] || this.zLastDestOf(e);
      if (destName === sName) return null;
      const parts = dep.split(':');
      if (parts.length !== 2) return null;
      let diff = (parseInt(parts[0], 10) * 60 + parseInt(parts[1], 10))
        + (this.zDelay[wdf] || 0) - nowMin;
      if (diff < -30) diff += 1440;
      else if (diff > 720) diff -= 1440;
      return diff;
    };
    const diffA = diffOf(a.wdf);
    if (diffA === null || diffA < -1 || diffA > 90) return false;
    for (const wdf in this.zTt) {
      if (wdf === a.wdf) continue;
      const e = this.zTt[wdf];
      const pos = this.zPosByWdf[wdf];
      let dirB;
      if (pos) dirB = pos.dir;
      else {
        const destName = e['__dest'] || this.zLastDestOf(e);
        const destIdx = STATION_IDX[destName];
        if (destIdx === undefined || destIdx === a.seg) continue;
        dirB = destIdx > a.seg ? '1' : '0';
      }
      if (dirB !== a.dir) continue;
      // A train live data says has already left this station is
      // ahead of A, not an overtaker still to come.
      if (pos) {
        if (a.dir === '1') {
          if (pos.seg > a.seg || (pos.seg === a.seg && pos.off > 0)) continue;
        } else {
          if (pos.seg < a.seg) continue;
        }
      }
      const diffB = diffOf(wdf);
      if (diffB === null) continue;
      // Long past its departure with no live "not departed" word,
      // the train is treated as gone (same rule as zNextTrainsText).
      if (diffB < -1 && !(pos && Date.now() - this.zPosAt < RELOAD_MS * 2)) continue;
      if (diffB < diffA) return true;
    }
    return false;
  },
  zTrainLabel(t, all, compact) {
    const info = t.info;
    const arrow = t.dir === '0' ? '↑' : '↓';
    // Car count goes right after the type (↑準急8 出町柳行).
    // When several trains share a line, drop the trailing 行 to save width.
    let s = arrow + (info.trainTypeJp || '') + String(info.carsOfTrain || '') + ' ' + (info.destStationNameJp || '') + (compact ? '' : '行');
    if (t.delay && t.delay !== '±0' && t.delay !== '+0') s += ' ' + t.delay;
    if (t.off === 0) {
      const sName = STATIONS[t.seg][0];
      if (this.zStopsAt(t.wdf, sName) === false) return s; // passing through
      if (this.zIsOvertakeWait(t, all) || this.zIsCountdownOvertake(t)) return '[[' + s + ']]';
      return '[' + s + ']';
    }
    return s;
  },
  // (zai-b29) Unified position-load failure header: "読込失敗" plus
  // the last successful load time when this session has one.
  zFailHead() {
    this.zHeadBase = '読込失敗' + (this.zLastOkHm ? ' 最終' + this.zLastOkHm : '');
  },
  zFetchData() {
    this.zHeadBase = '在線 読込中...';
    this.zApplyHead();
    try {
      wx.request({
        url: URL_POS,
        method: 'GET',
        success: (res) => {
          this.zClearRetry();
          try {
            const d = typeof res.data === 'string' ? JSON.parse(res.data) : res.data;
            this.zTrains = d.locationObjects || [];
            // Anchor the display clock to the position file's server-side
            // creation time (JST wall time). Some preview runtimes have a
            // broken Date implementation that produced absurd minute
            // counts, so the minute math below uses NO Date at all: just
            // this wall-clock anchor plus the 10-second tick count.
            if (d.fileCreatedTime) {
              const fc = String(d.fileCreatedTime);
              this.zPosDate = this.zServiceDateStr(fc);
              const hh = parseInt(fc.slice(8, 10), 10);
              const mi = parseInt(fc.slice(10, 12), 10);
              const ss = parseInt(fc.slice(12, 14), 10);
              if (!isNaN(hh) && !isNaN(mi)) {
                this.zNowMin = hh * 60 + mi + (isNaN(ss) ? 0 : ss) / 60;
                this.zElapsedSec = 0;
              }
            }
            this.zDelay = {};
            this.zPosByWdf = {};
            this.zPosAt = Date.now();
            for (const t of this.zParsedTrains()) {
              this.zPosByWdf[t.wdf] = t;
              let dm = parseInt(t.info.delayMinutes, 10);
              if (isNaN(dm)) dm = parseInt(String(t.delay).replace('+', ''), 10);
              this.zDelay[t.wdf] = isNaN(dm) ? 0 : dm;
            }
            const t = String(d.fileCreatedTime || '');
            const hh = t.slice(8, 10), mm = t.slice(10, 12);
            this.zHeadBase = '京阪 在線 ' + hh + ':' + mm + '現在';
            const hNum = parseInt(hh, 10);
            if (!isNaN(hNum) && mm) this.zLastOkHm = hNum + ':' + mm;
          } catch (e) {
            // Keihan shows a maintenance page (HTML) during maintenance,
            // which lands here as a JSON parse failure.
            this.zNoteFetchFailure();
          }
          this.zApplyHead();
          this.zRender();
          this.zFetchTimetable();
        },
        fail: () => {
          this.zNoteFetchFailure();
          this.zApplyHead();
          this.zRender();
        }
      });
    } catch (e) {
      this.zNoteFetchFailure();
      this.zApplyHead();
      this.zRender();
    }
  },
  // Timetable (for stop/pass judgement) is cached on the device, keyed
  // to the service date (zai-b25): the file is regenerated per service
  // day and weekday/holiday diagrams differ, so the cached copy is
  // reused only when it was fetched for the same date as the current
  // position file. A new service day refetches once (the file is
  // ~4MB over the phone link, so per-launch refetching is not an
  // option). If storage or the fetch fails, display falls back to
  // geometry-only brackets.
  zFetchTimetable() {
    // (zai-b33) Retry while the timetable is still missing: the
    // first attempt runs right after the first position fetch,
    // and later position fetches retry at most once a minute
    // until it lands. (Before b33, a failed first attempt —
    // cache miss plus a failed ~4MB fetch over the phone link —
    // left the whole session without stop/pass filtering.)
    if (this.zTt) return;
    const now = Date.now();
    if (this.zTtLastTry && now - this.zTtLastTry < 60000) return;
    this.zTtLastTry = now;
    try {
      if (typeof wx !== 'undefined' && wx.getStorage) {
        wx.getStorage({
          key: 'zaisen_tt3',
          success: (r) => {
            const saved = r && r.data;
            if (saved && saved.map && saved.forDate && this.zPosDate && saved.forDate === this.zPosDate) {
              this.zTt = saved.map;
              this.zUpdateTypeWarn();
              this.zRender();
            } else {
              this.zFetchTimetableRemote();
            }
          },
          fail: () => { this.zFetchTimetableRemote(); }
        });
        return;
      }
    } catch (e) { /* fall through to remote fetch */ }
    this.zFetchTimetableRemote();
  },
  zFetchTimetableRemote() {
    try {
      wx.request({
        url: URL_TT,
        method: 'GET',
        success: (res) => {
          try {
            const d = typeof res.data === 'string' ? JSON.parse(res.data) : res.data;
            const map = {};
            const dayType = this.zTtDayType(d.fileCreatedTime);
            let covTotal = 0, covHit = 0;
            for (const t of (d.TrainInfo || [])) {
              const m = {};
              const dia = t.diaStationInfoObjects || [];
              for (const s of dia) {
                m[s.stationNameJp] = s.stationDepTime;
              }
              if (dia.length) m['__dest'] = dia[dia.length - 1].stationNameJp;
              const ann = this.zTypeKeyFor(m, dia);
              if (ann) {
                if (ann.nstop >= 2) covTotal++;
                const resolved = this.zResolveType(ann.key, ann.kitahama, dayType);
                if (resolved) {
                  m['__type'] = resolved;
                  if (ann.nstop >= 2) covHit++;
                }
              }
              map[String(t.wdfBlockNo)] = m;
            }
            this.zTypeCov = covTotal ? covHit / covTotal : 1;
            this.zTt = map;
            this.zUpdateTypeWarn();
            this.zSaveTimetable(map, this.zServiceDateStr(d.fileCreatedTime));
          } catch (e) {
            this.zTt = null;
          }
          this.zRender();
        },
        fail: () => { /* keep geometry-only display */ }
      });
    } catch (e) { /* keep geometry-only display */ }
  },
  // Save a pruned copy: main-line stations only, keeping the raw
  // departure-time strings (needed for the next-trains display).
  // fcDate is the timetable file's own date; forDate is the position
  // file's date at fetch time — the cache is valid only for that
  // service date (zai-b25).
  zSaveTimetable(fullMap, fcDate) {
    try {
      if (typeof wx === 'undefined' || !wx.setStorage) return;
      const names = {};
      for (const pair of STATIONS) names[pair[0]] = 1;
      const pruned = {};
      for (const wdf in fullMap) {
        const src = fullMap[wdf];
        const m = {};
        for (const nm in src) {
          if (names[nm] || nm === '__dest' || nm === '__type') m[nm] = src[nm];
        }
        pruned[wdf] = m;
      }
      wx.setStorage({ key: 'zaisen_tt3', data: { at: Date.now(), fcDate: fcDate || '', forDate: this.zPosDate || '', map: pruned } });
    } catch (e) { /* cache is best-effort */ }
  },
  // (zai-b26) Service date (yyyymmdd) of a fileCreatedTime, with the
  // day boundary at 05:00 instead of midnight (03:00 until zai-b36;
  // moved to 05:00 in zai-b37 after overnight probing showed the
  // served files flip at 04:20-04:35). Keihan's files describe
  // an operational day — the timetable spans 05:01-24:30, with
  // past-midnight times written as 24:xx — and in the small hours the
  // served files still carry the previous service day even though
  // their creation timestamp already shows the new calendar date.
  // Keying the timetable cache by calendar date would poison it when
  // the agent is opened between 00:00 and the content flip; with a
  // 05:00 boundary, 00:00-04:59 counts as the previous service day.
  zServiceDateStr(fc) {
    const t = String(fc || '');
    const y = parseInt(t.slice(0, 4), 10), mo = parseInt(t.slice(4, 6), 10), dd = parseInt(t.slice(6, 8), 10);
    const hh = parseInt(t.slice(8, 10), 10);
    if (isNaN(y) || isNaN(mo) || isNaN(dd) || isNaN(hh) || hh >= 5) return t.slice(0, 8);
    const serial = (yy, mm, d) => {
      const y2 = mm <= 2 ? yy - 1 : yy;
      const era = Math.floor(y2 / 400);
      const yoe = y2 - era * 400;
      const mp = (mm + 9) % 12;
      const doy = Math.floor((153 * mp + 2) / 5) + d - 1;
      return era * 146097 + yoe * 365 + Math.floor(yoe / 4) - Math.floor(yoe / 100) + doy;
    };
    const s = serial(y, mo, dd) - 1;
    const era = Math.floor(s / 146097);
    const doe = s - era * 146097;
    const yoe = Math.floor((doe - Math.floor(doe / 1460) + Math.floor(doe / 36524) - Math.floor(doe / 146096)) / 365);
    const y2 = yoe + era * 400;
    const doy = doe - (365 * yoe + Math.floor(yoe / 4) - Math.floor(yoe / 100));
    const mp = Math.floor((5 * doy + 2) / 153);
    const d2 = doy - Math.floor((153 * mp + 2) / 5) + 1;
    const m2 = mp < 10 ? mp + 3 : mp - 9;
    const y3 = m2 <= 2 ? y2 + 1 : y2;
    const p2 = (n) => String(n).padStart(2, '0');
    return '' + y3 + p2(m2) + p2(d2);
  },
  // (zai-b24) Day type ('weekday' | 'holiday') of a timetable file from
  // its fileCreatedTime (yyyymmdd...): Saturdays and Sundays use the
  // holiday diagram. (zai-b26) Judged on the SERVICE date (see
  // zServiceDateStr; boundary 05:00 since zai-b37), so a file fetched
  // in the small hours is typed by the operational day it actually
  // carries.
  // Day-of-week comes from a civil-date serial number anchored on
  // 2026-11-02 (a Monday) — no Date parsing involved.
  zTtDayType(fc) {
    const t = this.zServiceDateStr(fc);
    const y = parseInt(t.slice(0, 4), 10), mo = parseInt(t.slice(4, 6), 10), dd = parseInt(t.slice(6, 8), 10);
    if (isNaN(y) || isNaN(mo) || isNaN(dd)) return 'weekday';
    const serial = (yy, mm, d) => {
      const y2 = mm <= 2 ? yy - 1 : yy;
      const era = Math.floor(y2 / 400);
      const yoe = y2 - era * 400;
      const mp = (mm + 9) % 12;
      const doy = Math.floor((153 * mp + 2) / 5) + d - 1;
      return era * 146097 + yoe * 365 + Math.floor(yoe / 4) - Math.floor(yoe / 100) + doy;
    };
    let dow = (serial(y, mo, dd) - serial(2026, 11, 2)) % 7;
    if (dow < 0) dow += 7;
    return dow >= 5 ? 'holiday' : 'weekday';
  },
  // (zai-b24) The TYPE_TABLE lookup key for one timetable entry:
  // "dir|dest|stopPattern" over the 42 main-line stations (stop set
  // only; '-' counts as a stop — it marks the run's boundary station).
  // Depot-terminating entries (dest = Neyagawa signal yard) are keyed
  // by their last passenger stop, as in the official PDF. Also returns
  // the Kitahama departure time (normalized to "H:MM") used by the T
  // disambiguation table, and the main-line stop count.
  zTypeKeyFor(m, dia) {
    let pat = '', nstop = 0, first = -1, last = -1, lastStop = '';
    for (let i = 0; i < STATIONS.length; i++) {
      const v = m[STATIONS[i][0]];
      if (v && v !== '99:99') { pat += 'S'; nstop++; } else pat += '.';
    }
    for (const s of dia) {
      const ix = STATION_IDX[s.stationNameJp];
      if (ix === undefined) continue;
      if (first < 0) first = ix;
      last = ix;
      if (s.stationDepTime && s.stationDepTime !== '99:99') lastStop = s.stationNameJp;
    }
    if (first < 0) return null;
    let dest = m['__dest'] || lastStop;
    if (dest === '寝屋川信号場') dest = lastStop;
    const dir = last < first ? 'up' : 'down';
    let kitahama = m['北浜'] || '';
    if (kitahama.indexOf(':') > 0) {
      const p = kitahama.split(':');
      kitahama = String(parseInt(p[0], 10)) + ':' + p[1];
    } else kitahama = '';
    return { key: dir + '|' + dest + '|' + pat, nstop, kitahama };
  },
  // (zai-b24) Resolve a type abbreviation: the file's own day-type
  // table first, then the Kitahama-time table for shared patterns,
  // then the other day type's table (covers national-holiday
  // weekdays, which are served by the holiday diagram).
  zResolveType(key, kitahama, dayType) {
    if (!TYPE_TABLE) return '';
    const own = dayType === 'holiday' ? TYPE_TABLE.H : TYPE_TABLE.W;
    const other = dayType === 'holiday' ? TYPE_TABLE.W : TYPE_TABLE.H;
    if (own[key]) return own[key];
    const t = TYPE_TABLE.T[key];
    if (t && kitahama && t[kitahama]) return t[kitahama];
    return other[key] || '';
  },
  // (zai-b24) Keep the header's type-table warning in sync with the
  // coverage measured when the timetable was fetched (or recomputed
  // from the cached __type fields). Under 85% coverage the table no
  // longer matches the timetable in use — time to regenerate it.
  zUpdateTypeWarn() {
    if (typeof this.zTypeCov !== 'number') {
      if (!this.zTt) return;
      let total = 0, hit = 0;
      for (const wdf in this.zTt) {
        const e = this.zTt[wdf];
        let nstop = 0;
        for (let i = 0; i < STATIONS.length; i++) {
          const v = e[STATIONS[i][0]];
          if (v && v !== '99:99') nstop++;
        }
        if (nstop >= 2) { total++; if (e.__type) hit++; }
      }
      this.zTypeCov = total ? hit / total : 1;
    }
    this.zTypeWarn = this.zTypeCov < 0.85;
  },
  // Next departures at a station, grouped by direction (zai-b27):
  // "↑準出1:準出3↓急淀3:準中8" — up to 2 toward Demachiyanagi under
  // '↑', then up to 2 the other way under '↓'. Computed from
  // the timetable (scheduled departure + the train's current delay).
  // Type abbreviations come from the live position feed when the
  // train is running, else from the official-timetable type table
  // (zai-b24, the entry's __type).
  // Origin stations have no departure time in the data ("-"), so termini
  // starting there show nothing.
  // Current time-of-day in minutes (float) for the next-trains math:
  // the server-anchored wall clock when available, else the local clock.
  // Deliberately avoids epoch/Date arithmetic (see zNowMin note).
  zNowMinutes() {
    if (this.zNowMin >= 0) return this.zNowMin + this.zElapsedSec / 60;
    const d = new Date();
    return d.getHours() * 60 + d.getMinutes() + d.getSeconds() / 60;
  },
  zNextTrainsText(segIdx) {
    if (!this.zTt) return '';
    const sName = STATIONS[segIdx][0];
    const nowMin = this.zNowMinutes();
    const cands = [];
    for (const wdf in this.zTt) {
      const entry = this.zTt[wdf];
      const dep = entry[sName];
      if (!dep || dep === '99:99' || dep === '-') continue;
      // A train whose destination IS this station only arrives here;
      // its listed time is not a departure.
      const destName = entry['__dest'] || this.zLastDestOf(entry);
      if (destName === sName) continue;
      const parts = dep.split(':');
      if (parts.length !== 2) continue;
      let diff = (parseInt(parts[0], 10) * 60 + parseInt(parts[1], 10))
        + (this.zDelay[wdf] || 0) - nowMin;
      if (diff < -30) diff += 1440;
      else if (diff > 720) diff -= 1440;
      const pos = this.zPosByWdf[wdf];
      // Live position verdict for this station: has the train already
      // departed it? Down trains depart into this station's own block
      // sections toward Yodoyabashi (off > 0) or beyond; up trains
      // depart into the next block toward Demachiyanagi (seg < segIdx).
      let notDeparted = false;
      if (pos) {
        if (pos.dir === '1') {
          if (pos.seg > segIdx || (pos.seg === segIdx && pos.off > 0)) continue;
          notDeparted = true;
        } else {
          if (pos.seg < segIdx) continue;
          notDeparted = true;
        }
      }
      // Past the usual 1-minute grace, a train is kept (shown '-')
      // only while fresh position data says it has not departed this
      // station yet. The freshness bound (~2 reload cycles) keeps a
      // frozen position snapshot from holding an entry forever after
      // auto-reload ends or the feed stalls.
      if (diff < -1 &&
          !(notDeparted && Date.now() - this.zPosAt < RELOAD_MS * 2)) continue;
      cands.push({ diff: diff, wdf: wdf, entry: entry });
    }
    cands.sort((a, b) => a.diff - b.diff);
    // Grouped display (zai-b27, user request): departures toward
    // Demachiyanagi first under '↑', all other departures under '↓',
    // at most 2 per group, e.g. "↑準出1:準出3↓急淀3:準中8". A train's
    // group is set by which side of this station its destination is on
    // (live direction as fallback for destinations outside STATIONS).
    const upItems = [];
    const downItems = [];
    for (let k = 0; k < cands.length; k++) {
      if (upItems.length >= 2 && downItems.length >= 2) break;
      const c = cands[k];
      let dest = '';
      const pos = this.zPosByWdf[c.wdf];
      if (pos && pos.info.destStationNameJp) dest = pos.info.destStationNameJp;
      let typeAb = '';
      if (pos && pos.info.trainTypeJp) {
        typeAb = TYPE_AB[pos.info.trainTypeJp] || String(pos.info.trainTypeJp).slice(0, 1);
      }
      if (!typeAb && c.entry.__type) typeAb = c.entry.__type;
      if (!dest) dest = c.entry['__dest'] || this.zLastDestOf(c.entry);
      const destIdx = STATION_IDX[dest];
      let up;
      if (destIdx !== undefined) up = destIdx < segIdx;
      else if (pos) up = pos.dir === '0';
      else up = false;
      const bucket = up ? upItems : downItems;
      if (bucket.length >= 2) continue;
      const destAb = DEST_AB[dest] || String(dest).slice(0, 1);
      // 4-car trains get a '.' after the type (see display rules).
      if (typeAb && pos && String(pos.info.carsOfTrain || '') === '4') typeAb += '.';
      // A train stays listed until 1 minute after its (delay-adjusted)
      // departure — or longer while live data says it has not departed
      // yet (see the hold rule above); whenever the remaining time is
      // past, it is shown as '-'.
      const mins = c.diff < 0 ? '-' : Math.floor(c.diff);
      bucket.push(typeAb + destAb + mins);
    }
    let out = '';
    if (upItems.length) out += '↑' + upItems.join(':');
    if (downItems.length) out += '↓' + downItems.join(':');
    return out;
  },
  zLastDestOf(entry) {
    // dia entries are in travel order per train; the destination is the
    // entry whose station is farthest along the itinerary. The timetable
    // object preserves insertion order, so take the last station name.
    let last = '';
    for (const nm in entry) {
      if (nm.indexOf('__') === 0) continue;
      last = nm;
    }
    return last;
  },
  // Focused mode: has this train already passed the focused station?
  // Down trains travel toward larger display indexes, up trains toward
  // smaller ones. A train inside the focused station's block counts as
  // "not passed" while it is at the station (down) or still approaching
  // it from below (up).
  zNotPassedFocus(t) {
    const f = this.zCenter;
    if (t.dir === '1') return t.seg < f || (t.seg === f && t.off === 0);
    return t.seg > f || t.seg === f;
  },
  // A station's display line. With bare set, the next-trains
  // countdown text is omitted (used by 'single' mode for the
  // approaching trains' stations, zai-b32).
  zStationLine(i, bare) {
    let s = (i === this.zCenter ? '>' : ' ') + STATIONS[i][0];
    if (!bare) {
      const nt = this.zNextTrainsText(i);
      if (nt) s += nt;
    }
    return s;
  },
  // Window the packed line list around the centred station's line
  // and push it into the L0..L13 display fields.
  zApplyLines(lines, centerLine) {
    let start = centerLine - 5;
    if (start < 0) start = 0;
    if (start > lines.length - 14) start = Math.max(0, lines.length - 14);
    // If the window would start on a train line (indented with a
    // full-width space), back up to that train's station line so the
    // first visible line always identifies the station.
    while (start > 0 && lines[start].charAt(0) === '　') start--;
    this.zLines = [];
    for (let k = 0; k < 14; k++) this.zLines.push(lines[start + k] || '');
    this.zFootLine = this.zClockText + ' ' + this.zFootText + ' ' + this.data.build;
    this.syncDisplay();
  },
  // (zai-b31) 'single' mode: the centred station, any trains stopped
  // there, and the nearest train per direction that stops at the
  // centred station and is still approaching it. An approaching
  // train is shown under the station line of the block it runs in,
  // except an up train already inside the centred station's own
  // section (toward Yodoyabashi), which follows the centred
  // station's lines directly.
  zRenderSingle(all) {
    const f = this.zCenter;
    const focusName = STATIONS[f][0];
    let downT = null, upT = null;
    const atStation = [];
    for (const t of all) {
      if (this.zStopsAt(t.wdf, focusName) === false) continue;
      if (t.seg === f && t.off === 0) { atStation.push(t); continue; }
      if (t.dir === '1') {
        if (t.seg < f && (!downT || t.row > downT.row)) downT = t;
      } else {
        if ((t.seg > f || (t.seg === f && t.off > 0)) && (!upT || t.row < upT.row)) upT = t;
      }
    }
    const lines = [];
    if (downT) {
      lines.push(this.zStationLine(downT.seg, true));
      lines.push('　' + this.zTrainLabel(downT, all, false));
    }
    const centerLine = lines.length;
    lines.push(this.zStationLine(f));
    for (let s2 = 0; s2 < atStation.length; s2 += 3) {
      const chunk = atStation.slice(s2, s2 + 3);
      const multi = chunk.length > 1;
      lines.push('　' + chunk.map(t => this.zTrainLabel(t, all, multi)).join(' '));
    }
    if (upT) {
      if (upT.seg !== f) lines.push(this.zStationLine(upT.seg, true));
      lines.push('　' + this.zTrainLabel(upT, all, false));
    }
    return { lines: lines, centerLine: centerLine };
  },
  zRender() {
    const all = this.zParsedTrains();
    if (this.zMode === 'single') { const rs = this.zRenderSingle(all); this.zApplyLines(rs.lines, rs.centerLine); return; }
    const focusName = STATIONS[this.zCenter][0];
    const bySeg = {};
    for (const t of all) {
      if (this.zMode === 'focus') {
        // Hide trains that do not stop at the focused station (the
        // timetable also excludes trains that never reach it), and
        // trains that have already passed it.
        if (this.zStopsAt(t.wdf, focusName) === false) continue;
        if (!this.zNotPassedFocus(t)) continue;
      }
      if (!bySeg[t.seg]) bySeg[t.seg] = [];
      bySeg[t.seg].push(t);
    }
    const lines = [];
    let centerLine = 0;
    for (let i = 0; i < STATIONS.length; i++) {
      const name = STATIONS[i][0];
      const tr = bySeg[i] || [];
      // In focus and omit modes, stations with no (relevant) train
      // are hidden too (the centred station itself always stays).
      if (this.zMode !== 'all' && i !== this.zCenter && tr.length === 0) continue;
      if (i === this.zCenter) centerLine = lines.length;
      lines.push(this.zStationLine(i));
      // Combine the block's trains onto lines of up to 3 trains each;
      // any remaining trains continue on the next line.
      for (let s2 = 0; s2 < tr.length; s2 += 3) {
        const chunk = tr.slice(s2, s2 + 3);
        const multi = chunk.length > 1;
        const line = chunk.map(t => this.zTrainLabel(t, all, multi)).join(' ');
        // Indent train lines with one full-width space: leading half-width
        // spaces are ignored by the Ink text renderer (seen in previews).
        lines.push('　' + line);
      }
    }
    this.zApplyLines(lines, centerLine);
  },
  zMove(d) {
    this.zUserMoved = true;
    let c = this.zCenter + d;
    if (c < 0) c = 0;
    if (c > STATIONS.length - 1) c = STATIONS.length - 1;
    this.zCenter = c;
    this.zRender();
  },
  // ---- radar engine (rdr-b15, prefixed r*) ----
// rdr-b17: same design as b16, but the Kyoto base maps
// are bundled PNG ASSETS (assets/base_home.png,
// assets/base_wide.png) shown through the <image>, not
// the b16 base64 embed. The official AIUI docs confirm
// bundled assets with application-root paths
// (<image src="/assets/...">), and Studio's AIUI Coding
// can upload the PNGs into the project — so the page
// stays slim and Studio edits stay small. The b16 embed
// (GitHub history) remains the fallback if bundled
// assets ever fail on device. The base stage therefore
// paints via imgSrc again (b15-style), with the asset
// path instead of the listener URL; everything else
// (want hint, early meta, prefetch order, zoom
// carry-over) is exactly b16.
// rdr-b16: startup-flow redesign (user design 2026-12-06).
// The home rain set is GONE: the listener no longer
// generates it, and this page opens on the EMBEDDED Kyoto
// Station base map (below, map only, no rain, no network)
// at the current zoom. The generation request now carries
// a want hint ("view:off") naming the frame that will be
// displayed first; the listener renders that frame first
// and publishes an early meta ("partial": true) right
// after it, then renders the rest. This page accepts the
// early meta, keeps polling for the final one, and
// retries any frame whose .z failed during the partial
// window. Prefetch order follows the same design: the
// displayed frame, then the same view's other offsets,
// then the other views (each from its +10). The view
// chosen on the base stage carries over to the here set
// (same zoom), whose +10 is the first rain frame shown.
// rdr-b15: instant view/time switching via canvas (user
// request 2026-12-06, on the vrf-b37..b43 canvas findings).
// Until b14 every switch re-pointed the <image> at another
// PNG and the picture blanked while it loaded. Now the
// listener also serves each frame as <name>.z — the green
// channel zlib-compressed (23.9 KB vs the 35.9 KB PNG,
// measured) — and the page inflates it in JS (verified
// byte-exact against Python zlib), expands it to ImageData
// and paints with putImageData (1 ms, vrf-b40). When a
// mode's frames land, ALL its views x offsets are
// prefetched in priority order (current selection first)
// in the background, one frame per task tick (the vrf-b42
// wedge rule: never a long synchronous loop). A switch to
// a cached frame is a single putImageData — no blank. A
// switch to a not-yet-cached frame keeps the current
// picture (status 読込中…) and paints when it lands. The
// cold-open base-map stage still uses the <image> PNG,
// unchanged, so first display is not slower than b14; the
// canvas takes over at the first painted frame and stays
// (a reload keeps the last frame on the canvas, the b10
// rule in canvas form). If a .z fetch or inflate fails,
// that frame falls back to the b14 PNG <image> path.
// inflateZlib: minimal RFC 1950/1951 decoder, no deps.
// rdr-b14: reachability probes while frames are not ready
// (user request 2026-12-02, after that morning's silent
// iPhone-Tailscale drop left the page sitting at 作成中 with
// no hint which leg was dead). Two stages, mirroring the
// path the data takes: A = a public HTTPS fetch (glasses ->
// phone relay -> internet), B = the listener's meta.json
// (phone -> Tailscale -> laptop). The not-ready status
// lines append probeText(), e.g. ' iPhone:OK PC:NG'.
// Probes run only while the current mode is not ready and
// stop on their own after ~2.5 min.
// rdr-b13: the startup default frame is the +10 min forecast
// (user request 2026-11-27, radar + odekake). _defPending is
// armed at open and by reload() (a reload re-runs the open
// sequence); the first frames to land select off === 10 via
// applyDefaultFrame. A manual time step disarms it.
// rdr-b11: a third here-mode view, 詳細 (detail): the current
// location at 1.5x the near zoom (user request 2026-11-14).
// The here cycle is now here -> widehere -> detail -> here.
// Server-side the detail view is the z12 View at scale 1.5
// (base_detail.png / detail[_pN].png from RadarGen).
// rdr-b10: never blank the picture during an update
// (2026-11-14, user request). Until b9, any not-ready moment
// (reload, here-mode staging) swapped the <image> back to the
// base map, and every swap left a blank while the PNG loaded.
// Now applyView remembers the last painted rain frame: while
// the current mode is not ready, a session that has already
// painted a frame KEEPS showing it (status switches to
// （更新中…）) and swaps exactly once when the fresh frame is
// ready. The base-map stage remains only for a cold open,
// when nothing has been painted yet.
// rdr-b12: BACK right after an interaction also exits
// (2026-11-16, user request). A tap or swipe arms the same
// 3 s pass-through window the reload-BACK arms: BACK within
// 3 s of the last tap/swipe is NOT consumed, so e.g. swipe
// then BACK leaves at once instead of reloading first.
// rdr-b9: BACK twice to exit (2026-11-14, device report on b8:
// the reload worked but the page ate EVERY back press, so the
// AIUI exit sequence never ran and the agent could not be
// closed). Now: a back press more than 3 s after the last
// reload consumes + reloads; a second press inside 3 s is NOT
// consumed and passes through to the OS exit.
// rdr-b8: BACK key reloads (2026-11-14, user request). Back is
// the first stage of the OS exit gesture, but it is delivered
// to the app first (seen in another app), so the page consumes
// it and re-runs the whole open sequence: back to the fixed
// set at the current frame, fresh /radar/request, geolocation
// and polling restarted.
// rdr-b7: dedicated rain-radar agent (2026-11-13).
// Changes from b6 (user device feedback):
// - Tap lockout: one physical temple tap could advance the view
//   TWICE (an extra GlobalHook after the Enter confirm armed a
//   second tap). After a confirmed tap, further tap gestures are
//   ignored for 700 ms.
// - Zooms: the z9 regional view is gone. Both modes are now
//   near z12 / wide z11 (the old z11 "current" range is the new
//   wide; near is a 2x zoom of it). Labels are the local set at
//   both zooms (off-frame ones clip, thinning the near view).
// - The fixed set is centred on KYOTO STATION, not home — the
//   startup map must not give away the home location in
//   screenshots. (View keys stay home/wide for file compat.)
// Layout: hint line moved ABOVE the image (user device report:
// text below the image falls outside the visible band).
// Generation is ON DEMAND inside the laptop listener (RadarGen):
// nothing is rendered periodically. On open the page POSTs a bare
// /radar/request to trigger a home-set refresh (the listener
// regenerates only when its stored frame is stale).
// Staged display (user design): at open, show the base MAP only
// for the current view — the map itself never changes, so it is
// served as its own file (base_<view>.png). Scale taps swap the
// base immediately; time swipes are remembered as the wanted
// offset. When the rendered frame is ready (meta answered_at /
// validtime change), the display switches to the rain image at
// the remembered view + offset. The here mode stages the same
// way: base-meta-here.json lands first (map), meta-here.json
// second (rain).
// - Home mode: frames centred on Kyoto Station; views home
//   (z12, 京都駅周辺) / wide (z11, 京都駅・広域).
// - Here mode: the page reads navigator.geolocation, POSTs
//   {lat,lon} to the listener (/radar/request), and polls
//   meta-here.json until the listener has rendered frames centred
//   on the current location; views here (z12) / widehere (z11).
//   Falls back to home mode when geolocation or generation fails.
// - Gestures (temple model from kensho b16 + b7 lockout): tap
//   (GlobalHook arm + Enter confirm, or a bare Enter) cycles the
//   view; swipe (ArrowUp/ArrowDown) steps the frame time through
//   the nowcast forecasts +5/+10/+30/+60 min and back.
// Layout follows the kensho b24 device findings: status above the
// image, nothing essential below it.

  rBase: 'http://100.124.235.107:18765/radar/',
  rToken: 'gchat-4c1d9a72',
  rModes: {
    home: { meta: 'meta.json', views: [
      { key: 'home', label: '京都駅周辺' },
      { key: 'wide', label: '京都駅・広域' } ] },
    here: { meta: 'meta-here.json', views: [
      { key: 'here', label: '現在地' },
      { key: 'widehere', label: '現在地・広域' },
      { key: 'detail', label: '現在地・詳細' } ] }
  },
  rMode: 'home',
  rView: 0,
  rFIdx: 0,
  rDefPending: true,
  rFrames: [{ off: 0, vt: '', display: '' }],
  rPollTimer: null,
  rPollLeft: 0,
  rHereReqAt: 0,
  rHereLat: null,
  rHereLon: null,
  rOpenAt: 0,
  rPaintedVt: '',
  rLastFrameSrc: '',
  rHomeReady: false,
  rHereReady: false,
  rHereBaseReady: false,
  rBasesAt: 0,
  rBaseLeft: 0,
  rProbePub: '',
  rProbePc: '',
  rProbeShown: '',
  rProbeTimer: null,
  rProbeStopAt: 0,
  rCtx: null,
  rFramesByMode: {},
  rPix: {},
  rPixFail: {},
  rPixVt: {},
  rFetchQ: [],
  rFetchBusy: false,
  rPainted: false,
  rCurKey: '',
  rHerePartial: false,
  rWantView: '',
  rPrefView: '',
  rPollMs: 3000,
  rOnLoad() {
    this.rOpenAt = Math.floor(Date.now() / 1000);
    this.rLastReqAtS = this.rOpenAt;
    this.rEnsureCtx();
    this.rApplyView();
    this.rStartHere();
    this.rStartProbes();
  },
  // rdr-b14: staged reachability probes (see the header
  // comment). rRunProbes fires both stages; each landing
  // updates its stage and, only when the composed text
  // actually changed, refreshes the waiting display via
  // rApplyView (so the base map is not re-set needlessly).
  rStartProbes() {
    if (this.rProbeTimer) return;
    this.rProbeStopAt = Date.now() + 150000;
    const tick = () => {
      this.rProbeTimer = null;
      if (Date.now() > this.rProbeStopAt) return;
      const ready = this.rHereReady;
      if (ready) return;
      this.rRunProbes();
      this.rProbeTimer = setTimeout(tick, 6000);
    };
    this.rProbeTimer = setTimeout(tick, 1500);
  },
  rRunProbes() {
    try {
      wx.request({
        url: 'https://www.jma.go.jp/bosai/jmatile/data/nowc/targetTimes_N1.json',
        timeout: 8000,
        success: () => { this.rProbePub = 'OK'; this.rRefreshWait(); },
        fail: () => { this.rProbePub = 'NG'; this.rRefreshWait(); }
      });
    } catch (e) { this.rProbePub = 'NG'; }
    try {
      wx.request({
        url: this.rBase + 'meta.json',
        timeout: 8000,
        success: () => { this.rProbePc = 'OK'; this.rRefreshWait(); },
        fail: () => { this.rProbePc = 'NG'; this.rRefreshWait(); }
      });
    } catch (e) { this.rProbePc = 'NG'; }
  },
  rProbeText() {
    if (!this.rProbePub && !this.rProbePc) return '';
    return ' iPhone:' + (this.rProbePub || '…') + ' PC:' + (this.rProbePc || '…');
  },
  rRefreshWait() {
    const t = this.rProbeText();
    if (t === this.rProbeShown) return;
    this.rProbeShown = t;
    const ready = this.rHereReady;
    if (!ready) this.rApplyView();
  },
  // The home frame counts as ready when the listener has answered
  // this open (answered_at) or a newer frame has landed; after ~2
  // min of silence, fall back to the stored (stale) frames.
  // rdr-b13: while rDefPending is armed, select the +10 min
  // forecast frame as the default display. Disarms once a
  // +10 frame exists in the landed frames; frames without a
  // +10 entry leave it armed for the next landing.
  rApplyDefaultFrame() {
    if (!this.rDefPending) return;
    for (let i = 0; i < this.rFrames.length; i++) {
      if (this.rFrames[i].off === 10) {
        this.rFIdx = i;
        this.rDefPending = false;
        return;
      }
    }
  },
  rStartHere() {
    let geo = null;
    try { geo = (typeof navigator !== 'undefined') ? navigator.geolocation : null; } catch (e) { geo = null; }
    if (!geo || !geo.getCurrentPosition) return;
    this.rHintText = '現在地を取得中…'; this.rChanged();
    try {
      geo.getCurrentPosition(
        (pos) => {
          const c = (pos && pos.coords) || {};
          if (typeof c.latitude !== 'number' || typeof c.longitude !== 'number') { this.rHereFailed(); return; }
          this.rHereLat = c.latitude; this.rHereLon = c.longitude;
          this.rHereReqAt = Math.floor(Date.now() / 1000);
          this.rHintText = '現在地レーダーを作成中…'; this.rChanged();
          try {
            wx.request({
              url: this.rBase + 'request',
              method: 'POST',
              header: { 'X-Talk-Token': this.rToken, 'content-type': 'application/json' },
              data: { lat: this.rHereLat, lon: this.rHereLon, want: this.rWantHint() },
              success: () => {},
              fail: () => {}
            });
          } catch (e) {}
          this.rPollLeft = 40;
          this.rBaseLeft = 40;
          this.rPollHereBase();
          this.rPollHere();
        },
        () => this.rHereFailed(),
        { timeout: 15000 }
      );
    } catch (e) { this.rHereFailed(); }
  },
  rHereFailed() {
    this.rHintText = '現在地が取れませんでした（京都駅を表示）'; this.rChanged();
  },
  // rdr-b16: the frame this page will display first, sent
  // with the generation request so the listener renders
  // it first and publishes an early meta. rWantView lets
  // the odekake shell override the view (its combo shows
  // the wide view while the engine's view is near).
  rWantHint() {
    const views = this.rModes.here.views;
    const key = this.rWantView || views[this.rView % views.length].key;
    return key + ':10';
  },
  // Stage 1 of here mode: the listener writes base maps + this
  // meta before rendering frames; switch to the current-location
  // MAP as soon as it matches this request.
  rPollHereBase() {
    if (this.rMode === 'here' || this.rBaseLeft <= 0) return;
    this.rBaseLeft--;
    try {
      wx.request({
        url: this.rBase + 'base-meta-here.json',
        success: (res) => {
          const m = (res && res.data) || {};
          const ctr = Array.isArray(m.centre) ? m.centre : null;
          const fresh = typeof m.bases_at === 'number' && m.bases_at >= this.rHereReqAt - 660;
          const near = ctr && Math.abs(ctr[0] - this.rHereLat) + Math.abs(ctr[1] - this.rHereLon) <= 0.02;
          if (ctr && fresh && near) {
            this.rMode = 'here';
            this.rHereBaseReady = true;
            this.rBasesAt = m.bases_at;
            this.rApplyView();
            return;
          }
          this.rBaseTimer = setTimeout(() => this.rPollHereBase(), this.rPollMs);
        },
        fail: () => { this.rBaseTimer = setTimeout(() => this.rPollHereBase(), this.rPollMs); }
      });
    } catch (e) {
      this.rBaseTimer = setTimeout(() => this.rPollHereBase(), this.rPollMs);
    }
  },
  rPollHere() {
    if (this.rPollLeft <= 0) {
      if (!this.rHereReady) this.rHintText = '現在地レーダーが間に合いませんでした'; this.rChanged();
      return;
    }
    this.rPollLeft--;
    try {
      wx.request({
        url: this.rBase + 'meta-here.json',
        success: (res) => {
          const m = (res && res.data) || {};
          const ctr = Array.isArray(m.centre) ? m.centre : null;
          const fresh = typeof m.generated_at === 'number' && m.generated_at >= this.rHereReqAt - 660;
          const near = ctr && Math.abs(ctr[0] - this.rHereLat) + Math.abs(ctr[1] - this.rHereLon) <= 0.02;
          if (ctr && fresh && near && Array.isArray(m.frames) && m.frames.length) {
            this.rMode = 'here';
            if (this.rFIdx >= m.frames.length) this.rFIdx = 0;
            this.rFrames = m.frames;
            this.rFramesByMode['here'] = m.frames;
            this.rApplyDefaultFrame();
            this.rHereReady = true;
            this.rKickPrefetch('here');
            this.rHintText = 'タップ: 切替 / スワイプ: 時刻 / バック: 再読込'; this.rChanged();
            this.rApplyView();
            if (m.partial) {
              // rdr-b16: early meta — the listener is still
              // rendering the rest of the set. Keep polling
              // for the final meta; frames whose .z failed
              // against not-yet-rendered PNGs are retried
              // when it lands (the branch below).
              this.rHerePartial = true;
              this.rPollLeft = 20;
              this.rPollTimer = setTimeout(() => this.rPollHere(), this.rPollMs);
            } else if (this.rHerePartial) {
              this.rHerePartial = false;
              for (const k in this.rPixFail) if (k.indexOf('here|') === 0) delete this.rPixFail[k];
              this.rKickPrefetch('here');
              this.rApplyView();
            }
            return;
          }
          this.rPollTimer = setTimeout(() => this.rPollHere(), this.rPollMs);
        },
        fail: () => { this.rPollTimer = setTimeout(() => this.rPollHere(), this.rPollMs); }
      });
    } catch (e) {
      this.rPollTimer = setTimeout(() => this.rPollHere(), this.rPollMs);
    }
  },
  // rdr-b15 canvas engine. Frames are keyed
  // mode|viewKey|vt|off; rPix holds ImageData, rPixFail
  // marks frames whose .z path failed (PNG fallback).
  rEnsureCtx() {
    if (this.rCtx) return this.rCtx;
    try { this.rCtx = wx.createCanvasContext('cv'); } catch (e) { this.rCtx = null; }
    return this.rCtx;
  },
  rFrameBase(viewKey, f) {
    return viewKey + (f.off ? ('_p' + f.off) : '');
  },
  rKeyOf(mode, viewKey, f) {
    return mode + '|' + viewKey + '|' + (f.vt || '') + '|' + f.off;
  },
  // Queue every frame of a mode for background expansion,
  // current selection first, then the current view's other
  // offsets by distance, then the other views. A new vt
  // drops the mode's stale cached frames first.
  rKickPrefetch(mode) {
    const frames = this.rFramesByMode[mode];
    if (!frames || !frames.length) return;
    const vt = frames[0].vt || '';
    if (this.rPixVt[mode] !== vt) {
      this.rPixVt[mode] = vt;
      for (const k in this.rPix) if (k.indexOf(mode + '|') === 0) delete this.rPix[k];
      for (const k in this.rPixFail) if (k.indexOf(mode + '|') === 0) delete this.rPixFail[k];
      this.rFetchQ = this.rFetchQ.filter((j) => j.mode !== mode);
    }
    const views = this.rModes[mode].views;
    let curView = mode === this.rMode ? (this.rView % views.length) : 0;
    // rPrefView (odekake combo hook): prefetch around the
    // view the SHELL is displaying, which can differ from
    // this engine's own view. Unused in the standalone page.
    if (this.rPrefView) {
      const pi = views.findIndex((v) => v.key === this.rPrefView);
      if (pi >= 0) curView = pi;
    }
    const curF = mode === this.rMode ? this.rFIdx : 0;
    // rdr-b16 prefetch order (user design): the displayed
    // frame first, then the same view's other offsets by
    // distance, then the other views — each starting from
    // the +10 default frame, then by distance.
    let defF = 0;
    for (let i = 0; i < frames.length; i++) if (frames[i].off === 10) { defF = i; break; }
    const orderFrom = (c) => {
      const o = [];
      for (let d = 0; d < frames.length; d++) {
        const a = c + d, b = c - d;
        if (a < frames.length) o.push(a);
        if (d > 0 && b >= 0) o.push(b);
      }
      return o;
    };
    const vOrder = [];
    for (let d = 0; d < views.length; d++) {
      vOrder.push((curView + d) % views.length);
    }
    for (const vi of vOrder) {
      const order = orderFrom(vi === curView ? curF : defF);
      for (const fi of order) {
        const f = frames[fi];
        const key = this.rKeyOf(mode, views[vi].key, f);
        if (this.rPix[key] || this.rPixFail[key]) continue;
        if (this.rFetchQ.some((j) => j.key === key)) continue;
        this.rFetchQ.push({ mode, viewKey: views[vi].key, f, key });
      }
    }
    this.rPumpQueue();
  },
  rPumpQueue() {
    if (this.rFetchBusy) return;
    const job = this.rFetchQ.shift();
    if (!job) return;
    this.rFetchBusy = true;
    const done = () => {
      this.rFetchBusy = false;
      setTimeout(() => this.rPumpQueue(), 30);
    };
    try {
      wx.request({
        url: this.rBase + this.rFrameBase(job.viewKey, job.f) + '.z' + (job.f.vt ? ('?v=' + job.f.vt) : ''),
        responseType: 'arraybuffer',
        timeout: 15000,
        success: (res) => {
          try {
            const gray = (res && res.data) ? inflateZlib(new Uint8Array(res.data), 448 * 286) : null;
            if (gray) {
              this.rPix[job.key] = this.rExpandFrame(gray);
            } else {
              this.rPixFail[job.key] = true;
            }
          } catch (e) { this.rPixFail[job.key] = true; }
          if (job.mode === this.rMode) this.rPaintCurrent();
          done();
        },
        fail: () => {
          this.rPixFail[job.key] = true;
          if (job.mode === this.rMode) this.rPaintCurrent();
          done();
        }
      });
    } catch (e) {
      this.rPixFail[job.key] = true;
      done();
    }
  },
  rExpandFrame(gray) {
    const ctx = this.rEnsureCtx();
    const im = ctx.createImageData(448, 286);
    const d = im.data;
    for (let i = 0, j = 0; i < gray.length; i++, j += 4) {
      d[j] = 0; d[j + 1] = gray[i]; d[j + 2] = 0; d[j + 3] = 255;
    }
    return im;
  },
  // Paint the current selection. Cached: one putImageData.
  // Failed: the b14 PNG path. Missing: keep the current
  // picture and say 読込中… (or the base-map stage when
  // nothing has been painted yet).
  rPaintCurrent() {
    if (this._oMode !== 'radar') { if (this._oMode === 'combo') { this.rComboView(); this.syncDisplay(); } return; }
    const views = this.rModes[this.rMode].views;
    const v = views[this.rView % views.length];
    const f = this.rFrames[this.rFIdx] || this.rFrames[0];
    const key = this.rKeyOf(this.rMode, v.key, f);
    const status = v.label + '  ' + (f.off ? ('+' + f.off + '分予測 ' + f.display) : (f.display + ' の雨雲'));
    const im = this.rPix[key];
    if (im) {
      const ctx = this.rEnsureCtx();
      if (ctx) {
        ctx.putImageData(im, 0, 0);
        this.rPainted = true;
        this.rCurKey = key;
        this.rCvClassBuf = 'cv'; this.rImgClassBuf = 'radar gone2';
        this.rStatusText = status; this.rChanged();
        return;
      }
      this.rPixFail[key] = true; // no canvas after all: PNG path
    }
    if (this.rPixFail[key]) {
      const suffix = f.off ? ('_p' + f.off) : '';
      const q = f.vt ? ('?v=' + f.vt) : '';
      const src = this.rBase + v.key + suffix + '.png' + q;
      this.rLastFrameSrc = src;
      this.rCvClassBuf = 'cv gone2'; this.rImgClassBuf = 'radar';
      this.rImgSrc = src; this.rStatusText = status; this.rChanged();
      return;
    }
    if (this.rPainted) {
      this.rStatusText = v.label + '（読込中…）'; this.rChanged();
      return;
    }
    const bust = this.rMode === 'here' && this.rBasesAt ? ('?v=' + this.rBasesAt) : '';
    if (this.data.cvClass !== 'cv gone2') this.setData({ cvClass: 'cv gone2', imgClass: 'radar' });
    this.rImgSrc = this.rBase + 'base_' + v.key + '.png' + bust;
    this.rStatusText = v.label + ' の地図（作成中…）' + this.rProbeText();
    this.rChanged();
  },
  rApplyView() {
    const views = this.rModes[this.rMode].views;
    const v = views[this.rView % views.length];
    const ready = this.rMode === 'here' && this.rHereReady;
    if (!ready) {
      if (this.rPainted || this.rLastFrameSrc) {
        // rdr-b10: a frame was already painted this session —
        // keep showing it until the fresh frame is ready.
        // Only the status changes.
        this.rStatusText = v.label + '（更新中…）' + this.rProbeText();
        this.rChanged();
        return;
      }
      if (this.rMode === 'home') {
        // rdr-b17 cold open: the bundled Kyoto base map
        // asset — no network at all. Scale taps swap
        // between the two bundled zooms; the chosen zoom
        // carries over to the here set when it lands.
        if (this.data.cvClass !== 'cv gone2') this.setData({ cvClass: 'cv gone2', imgClass: 'radar' });
        this.setData({
          imgSrc: '/assets/base_' + v.key + '.png',
          status: v.label + ' の地図（作成中…）' + this.rProbeText()
        });
        return;
      }
      // Here base stage: the current-location map (listener
      // PNG) while its frames are still rendering.
      const bust = this.rBasesAt ? ('?v=' + this.rBasesAt) : '';
      if (this.data.cvClass !== 'cv gone2') this.setData({ cvClass: 'cv gone2', imgClass: 'radar' });
      this.rImgSrc = this.rBase + 'base_' + v.key + '.png' + bust;
      this.rStatusText = v.label + ' の地図（作成中…）' + this.rProbeText();
      this.rChanged();
      return;
    }
    this.rPaintCurrent();
  },
  // BACK key: full rReload, identical to closing and reopening
  // the agent — reset to the fixed set at the current frame,
  // drop all ready flags, stop every poll, then run the open
  // sequence again (request ping, home poll, geolocation).
  // Since rdr-b10 the picture itself is NOT dropped: rApplyView
  // keeps the last painted frame on screen until the fresh
  // one is ready.
  rReload() {
    this.clearTapArm();
    if (this.rHomeTimer) { clearTimeout(this.rHomeTimer); this.rHomeTimer = null; }
    if (this.rPollTimer) { clearTimeout(this.rPollTimer); this.rPollTimer = null; }
    if (this.rBaseTimer) { clearTimeout(this.rBaseTimer); this.rBaseTimer = null; }
    if (this.rProbeTimer) { clearTimeout(this.rProbeTimer); this.rProbeTimer = null; }
    this.rMode = 'home';
    this.rView = 0;
    this.rFIdx = 0;
    this.rDefPending = true;
    this.rFrames = [{ off: 0, vt: '', display: '' }];
    this.rPaintedVt = '';
    this.rHomeReady = false;
    this.rHereReady = false;
    this.rHereBaseReady = false;
    this.rHerePartial = false;
    this.rProbePub = '';
    this.rProbePc = '';
    this.rProbeShown = '';
    this.rPix = {};
    this.rPixFail = {};
    this.rPixVt = {};
    this.rFetchQ = [];
    this.rFramesByMode = {};
    this.rCurKey = '';
    this.rOpenAt = Math.floor(Date.now() / 1000);
    this.rLastReqAtS = this.rOpenAt;
    this.rStatusText = '再読込中…'; this.rHintText = 'もう一度バック: 終了'; this.rChanged();
    this.rApplyView();
    this.rStartHere();
    this.rStartProbes();
  },
  rCycleView() {
    const views = this.rModes[this.rMode].views;
    this.rView = (this.rView + 1) % views.length;
    this.rApplyView();
  },
  rStepTime(dir) {
    this.rDefPending = false;
    const n = this.rFIdx + dir;
    if (n < 0 || n >= this.rFrames.length) return;
    this.rFIdx = n;
    this.rApplyView();
  },
  // ---- odekake shell ----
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
}
</script>

<page>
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
