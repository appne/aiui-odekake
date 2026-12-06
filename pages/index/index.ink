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
//   combo  (default): zaisen 'single' lines on top, the radar
//          wide view below (home/here auto-switch as in radar).
//          Swipes step the radar forecast through
//          現在 -> +5 -> +10 -> +20 -> +30 (the combo subset of
//          the radar offsets; no +45/+60 here), as in radar.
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
// ASSEMBLED by tools/merge.py from aiui-zaisen (zai-b44) and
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
const RELOAD_GUARD_MS = 10 * 1000;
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

const BASE_B64 = {
  home: [
    'eJztncuR67xygFlacqHiglVi1SyUhRNwHk7CYdw8vLgpOIY/A+dCC+h3owGCFDWjeXSdo5H4AIH+2Hg2gHE8WS4X+jZNTwemgpim2cnlMs/BI9KpSiB4kw5iWaZhHUTWwQVHh+Eq/7DbzgRdH5KfzF9yLI7LzudviVbdCfxSIBhM+lLy86wwEjPERJ9MSc1hpYCE4uN3wE+RSmdH4LcWcHfyM/SW5Y/fOfwebEgQnDJDMLwEby2N88fxO10gfWON30SQhEf+lT588szPdBKvn2fKItns2CRHyEAB3tP8JJpz4gcwr9f34feK1yHkR98npRLNr0yc+51scFnwAZ4fGyRlplj+lfz2AZymhAyNEOwvWeIfv2P81hUfoPLPdICyTMlMfwe/qCx6PkwI9ToHcrkUlVIo9uYyeSW/xAti7OyPqiwjniR4Qf2lnx8UvRg94Zfeoz75979fyS+FdZBfs57DTK4hwbpsPnaeH/jowmSDmVL6kTEKv1W1HzzAXny5oiQ5yPVKVZk/fsf5gQXgD8REZ/l7/oKZaZmBvozfvx+8EjH6m75ECDuf3xHBLqVFUuXHbYfRl3Is2A4oG/ezBFEJH/iN1ELXVU7MNOEbtf/C1n0/P5VzQuuBCFatDenBX6RXAOx8flcEvyu/VYuiRt98hVSku/Tbz4+gma+v4xf0Wz0ZWvo/FfXLAuCleooqVFV+GOPBSj4pJZ00AoPyb1ftU0VtWaj1V88/P5cfVK3asu9pFbuyklPfvqJmgan9p4wi9Y7sjeAefhSfK7Xc0/8U+5ig54d55x8/FZun+e0xv7fml8I5m1+SgEdxcA8/CgK+SQ8k8tsbuT38CNqSnkpPjvPOPbIvys/I0ac1+KF5NgkCP3OImiJJi65Kvy9q/fxowGhZVFyep/fHbze/20Po655EvCW/ffefkn+G0iC4UYTind22l5ndUPoTYrLq1A1Kpd/X8nu9cJqbJDS/ZUFlGZ15KU721V72jhclgXiLsWOGcAa9P367+O2xOJHfxG8ua7ENCIagVDNriEiBKScvTnfkoMfwPfjxKyX02vz+r1OmnRWul8s78ztG79fx843toMkXsEmpljuv4TVybXGox/qOpSjhcvS+nN9rsl1IYdFdGSIIykIYv4K7Y8ZVelC/h281OYSP342ZY8Qxb438dfM7BuL38TtY9L0pv1Cedhes8OsvAUX9dX7VlmLqP6sm4Rg+DJn4GXoQl2f5XU/gVyT6yDCSaDE8hRdstsXdII0+OVm/T3dBJSkoz9Czcja/E+ovP57fM3nn+/Eryr6A33GCYYgq9c3MFFysW/zs9XxBM2Ia374y4npdgodJhJ7nt7si0nPDfn46Wc2TWwKtQMNMf3dlXxc/Y3x7+fGjAu+rOr0X2t8fvx3yhvz6ZB8/nbYwMFQ20LBAiykRDd6q8JMuyX389gkmjFxdOtn9UH7DMAA/dCSa6S+dfRW/4wDfkl+Ygz7RoE/JofRVL0iA1oTooXhw5Rvkr/beXFCqELXgZRsRPMrPQNMx2oK3i99ugL38em2QNFglyPhWsDF0lFZ/lfNmvX2uTtAgOPpfb9U/+9IRxzuOyW/jN8iMoLltf3/8DklqyxTR701m4N9nesLy/EmAtA6Mcmakxvs9pb6qORSqlr6Sn4Q/k6Pud+JXtabwZhqWC26ds8Gh//qgv8ohk4HGFggHXbHYW/5RBtGtjtEU67b20kHvp/GzFgZfiKFyfF+hOno6v9sv5LeXoFGPvnVmgFTCDWiGnIcW/No5qFRR+/hBBronOSDV4auz+e1hWGkoBP0Se/nZ+/KtaX5z5memB7H9MUubfyoLpPD4QNgBvhW7m0RsOylyDTb7xOMTXprfwy/xKO2P58MOlfzzd/EbT+EXJkQ02HeHqYemr2B/j0QrXHlCnpjbw+CWBVqGwzpwFsVkAFpzktm29NZAKQHwmelR2Ud/O6dL7+L3GiHtIcn9w4J0V+InS0DMs7O/GRr3mh9P6/S9pYt2JaILOrqkO/vQbEOo0nvdRfBH8Svrn7Plxxnsq/h1muCP4pfETK+Dz15RJZWroUifWa6HqosKfhCHot/a8uuTHoC2FuCfxBH4dfwK0Yf0RS/k1wPwzfk9OciwJwe1Q699Yrr4K/xK6U8DF4LVmxr8dtZf6nJ10h//Z/nt0dY+ciW/mRan67ivPxXckKicr66WQYsNggvVH78v4ocAP4HfP53Sye9pf2txHKPUBRcVPWgFlSP8JPcc1GC9LjtpwaxydV0vt1HXqxvCq5sBva/m97RQB6couOUJ1LHuBEPT/CT8CZZGJpLwjRsYvBgPURx4XGoD4k0nQZI2Fl9HvJBeKvr7x+8YP+z4nhmXdJwiOhqK+nn8unPPR5IaAeoRBcPPTVuwUjm8wW+G5VnlJDb6r4//0yS9OWosilcZbDoJ3ky/rltbxt/4eAuFHy1Zdy6/ntJ7B78sYcVIEwMFKC1YtAE/5UXY5GeCSPEmisgvM7wyP8hSCVxliWQjNxPHxqJF7s1LsWgtd3aQ33yy/b0zPzK4xI8Gm6T/tJPfePt+/DbFqX+zaSLJn2x5EvBrnnD81Nw/4Qff1ZCFlH/MD/LPPn7mEfNW80OXfzJ5+4/fbn5SwSz45brL2skP2xDfiV8KsHlBhV9IsIKmWeHs5UffOLALrJA8c7UTvnl+647805WADX5FXLenvcf8oFkDXzy/3t6HTYIJ1uMzBbjRuWPSJP2CTX5cGw/Lv0V9msBSfgn81iEP81JFxpR/+/jZNgQr0DtBBsl4lh9h/D38xP4sPxnHUPXP2hYdXr6AH2EsLLCDH5DbcM+l9Sxz7Hz36kT+BJV0VUWgVu8L6p9KfdB2XzI64eeahTO6ZIAFbvOzVVCqQ1tuLr761drNT8xPWPbzu2iKGt+s702/Qn7p95TWa+vkt+gJKMKv2gta8OMIga+QcOLG+sAxlvF7PBNuMVa4h99i+5OrhZ+L9jR19oCW/IaQ33b/y0/hpz0QmR+N2Q8rbTEWaKB07zcG+An84OMIP8ZmlEMqKujBF8/vQbTSQLfrSvkvPeL4sa49Py3Cj8Yg0sFG57V0k+XP+aa4lVqBkw1+HQD/8XKIX6vS4hUJnXuOIEUHi0K5Gr5z6oqVUfbySzcX/Cp+g0HsW0oIkt7iZ3teXMUKorqTn9hfWX/548eH3pifNP98+6HFz9ELJ6iIIL2kSOppTwLRmaF9IfeZ+7sqpRW6BT/0s6Gx0uC9UNr167+cwM89QbZp3LXk5z8eIH3554/ft+PXkIdW4YYteklcHUa40T6SHuYMSz0XKirU2UHQUFAVUzkI4384UgyHdP6J94QP64GWL8rZ862df5KiTPSghHgBv6h1nkIIKpxhcRiomko/0U4LVjWYrgIx5MfhVZYaDGPQKVP3rg+QJ3D/9S7Psz9+WX4lv2qtM1ykIJC0DmO44hCchP+u7ClgdVZH6+33JNtT4en5ovQqDWwBkhdhw8uC2orThPVPWHvoJfyqkTjGb7M/OhmmO+n4RdvcVqWz/6UlPUk3Vwk/6XRRpwEWRMGsm/zHr5Qv4Sfyjvz2Oevqgu6ghC+CUGneu8WvIxvezU+ESsKih5RivtBy5S/iN80lsqDm0jwlmlD+chsCZTt7FASVCqHSDOiY/Znu0BmerTo/B7WNMQYXd40qfvHoH8+d3sFuh9BTX8cPHBfUzC749dX8zIoHyFH2v8VxCPhTnH1DfkqauWdlkRDDxonyTPcLgQgczc8Nsffwo/F3itWErwfz87mojYefH8pnaNGnYvBJ+E0iVi/wOdGOOTvB/G+nTCZf7yj5CgsklYCrVTFVFlcZYMc9t9KHAaWmfMj6LN43wvFw/hOKXxLh5wjS3Gsakjfvm4rzug7urE39rcKPXshX87Prz5/Az2Y2at2B0P6+jp/4z8PorcozMY6rirxi+cb8euqdKfCgH9T6Pg880Qd9EuKCRsgZNlblBmspIb/cS6L5lSJsaEFYfudw83f95qnPXn6gjZfz0+2HM/iFJQse87nrl/HzuYQr4QZ556DAY36FOt6GX9jhuYUSbqF+xxzVsGbn7I9U56smLo9zaxyHvhbe',
    'QcGJ5zdCxbSssJh61kDFHmWYmqXjxy9MqR/Fb1k+w/4OCJWY7tXmEm7QVQDPz2q6KKMIW0C3yU9dCPyE4rpO2NTT9jdCjjkyLfHlhaJRrq3yCyTFZPku/MhRFl5vKQBV+V/NP0/iR29EnV96Kr1reRYgfB0ph1yRpcs/1dyXn8YvCaxUBgCX2SxV3ba/nmH3qP2XShMqdDQ+fErBT+Rhf3J2kDdopCwTUgTGyBUWNtQD/CgRL+J3eZofWqDYH89rRR0p+8MDdqky3fPiYAW7ZNKc6Iu8CwM9NrJqTz7iN2IWuVIGafpfyr/d/FSsn+GXE4lfPL+n9x/zJSCgI4DG/uKl5o7yM/kwqX84xI/oEcGSX83+WgDP4ocPVxzP5AcEhV5KbDaPddAztVi1pIk5kjT0crWKD/jl2ri1v0FqjEf4SS10DflVy7/2qlqzf/pBfvAx4P+z+ekJiVmP8G3A+VlqqXFWHH03S155Y4NhF3bfEsJB+YfKX4tabfGKyG10LXZRZ1JUGzXjD+pV6ecXdMjDo3fzI4jE8aX8BsQHX9Ha7FY3aqm5s/hx8bXahkmTH0lfGm8xrc/hh9nnq/iRYPzE71ppsaz+4xEClJg0+M2zuTq15uUJaHpo6TV+Sj8H+amFXGkEvnY9IzuD34vtj+QT+FE91/FTrZK6/T3FjyxtixvJefyk/Hs1P4xncqigeM7dUvAjUPoHtTNn7l4DfpWOAeu/W/HE7k3dvn1YIHyTEFjJvItglHlu11+e3kFaxxfiCTy3MUKZ1uaXCEg70/AD61t5oKrgVxkG3pW43RvpsB+4jUUHQF/6oe1ttB++Ab9FATNCDYj1dfx2AzyJH1tdge/k/NPVuIBg4J4WdHSm0izsAY0VX47zc/kX559q9EIPZOxM3gELjBK/nYUW9ZeKnM1vtDE1M/Dka9hRXSkrK/xKkfVdavaHv6j2dCR5+y0wStJ2IfjT+WldsAyFT8bp/FwtdJc6dJy/AT+qLZsZ8emEylA1yCo/k63KbjQlv1LsGpIoEM3G0nNN0eSQX3XkO4wTF+JQYLwZP90XTdEzCq1ObKnyM/4TDufO8ffZzkJ8Oq0JYHUIjsOHeAfRqztm//H743dYtP4UvxTTNHeFGhUuKRv83MHD/JSPU7ln4V6h9cx79dGU6Qi/59/BVnwNv3bkmZ/rZ6tsBs79oM0JKvbZagZ1EnHeP5jKEddCa6ih0EiY9CLWnzj+Xok4x+SP3/jd+El8K/waO9QWjp4Vfny6fqY2f8UhOJ7G9HnrCsRGYBKP1dC7p9nLze6m8POP3/E0ps+fzE+P8ATTw1I7yEkFQ4XPHqnw21L+5jJnPfyKSRxlmpSXZM5O/6dTXrR/hyDqH0Gq7FGLrYfJHBIibftbFuyUka6ZFD1yhADPcRf3yEuinko1BXBTH8E7WpAEflM3v1fUP9+Ln56BQvxW4md6UPMxurQzlT+Tnww/7+FHzVluoMv8sUD0+F8txBm9iXlgFyInjoDFuqDsRtqbxvZaTBmqUDMuBzpl5v18pP9N+EENxkatVt9X/PThHf3XZYgyUAFGlUMHh07ec8xMnJaRKJ+cWhpv2+WfbOzjspFwwDNf98dvRn5qKsM6TGqwFxnh9E0Q5Ubqk1NJ4+2H8qNev/4WRLhWYMnLJbjZtlhkVgS7UGeOKzOSc+NI5iiO9CoxlRSm7HOfTooogkuyRfsG/Ci2DLBsy7SQQqoa/LZYY3jK/GSqHxDM802dF752IzUJCdKXbO9mpo2WCrCjSxjzeqJIevmd0Adfl8/lJ55NNjxxrBhocgM4OtF8YXHud26kJiFl8m5zGgj8HfxiqfNrtNoDqNoXpuTH6w/g/As1sfYhsqtHNK9TElKmLvV93m5jk5/6oVoPwXJ9masctJRSZPCv4/eS8QeJ/ifwU+AsRM4/zfwZnt22qvYe87NeUSYhRepuuGrN6/nB24R/P52fI2iWNrf8OtYqm12+6WxOHyFPQ6mADohvJIaUnS7a/sSN1CXEpe6G/WI40T1WQHEIaW8l1eKDjwH/f2r+yfP1LKyQXx8yB6tyeOXSD2ZBgf1Byw/n1/K6GLZ+Km6knAyImk3cTXcv7NFKpaM3H+OqaMyPfohM35mfN73oFMwmXWFGaZ6pOQ6yKkHbjZST8bX8iOGX8KtIkYOmliImTNpD7SGFh8brgw0E8AFjoj3jBlC1qlsOpWQbhazUJcImjvfQqTqyVQ5jDO07iV0XnOsH+EJ+88IDENNRj7qqqBeLOzY51kgQrkiHg/JPX+87bhrGl8NM5xe1/mFmk0WXbZhieYtmHqvAK+gVc2BuC8W8OoyPDYfSuzATtC32jE4dCvDF/OZvyq9NL5tujbCNooqp5IbvxQ+ZxfUX3mXxVfwKIqAk5EeZ5Z6Rinkb34yZ6CxNkZxF0VKVEsFqXPlwAegR5o2SspH8+Ey6TZeB+PgKv6HRflBPyPceJFWLvtKll9yISKWe5bcsmx1j81x2thQCz8RFaRbSTn2MroytO6xIP664mUM1qeMN1bLwaj8xv6D9/k35rev9fm9eQfzEAs/kd7OHanIOv5a8vPxrwFiWK9RApWjcGCwiASz3LA1fklnZKW0uHojadNzEVg5TjZ+r/jcOlS40UizQGKqmldxufhfN7/n5myrGgUashnl/OV+12RSm8ngKUJRzRTV15msrYvgplUbuT/jjpi4owt5eyDFO1aiAHrO/b8JPM8GwBGLZzOBrK7Kf301fUIT9ufzumIgp2MXgoLBua0LRvFI3tqEXg5SDiMQtXzFThpoPX9TVWkVRNjr5d23zTbpZFxbuwU449ynI1ELVs/v5jY8kfyt+dyRS8oPDGaJqi2iA5/C7ze/E75EgQHiaQOQkok7P8o35ddZbktxd06HglxWgSkVtrbU+rTKAVoxuRmAi1cLsuleHKWq3UlHaN36b7upBuK+ALJJtveaSmphfTQY1Ixq+333TL1Y0hJkhputdE9z8COMaS1EgPtjdChk3p8lH8X+oVh3cze/x8mwi/Ex+bih8Vt/LLucshivNpZhmaCy+jt/sfSTGM/jxwcqY9+MvTqDEICEGLYSzvnxj7geQ3lZIOBCfxa+oxCvZy6dZFxb5USNSzXtf0omcmYZRfSTcvlTbAvx09dQHuoOfUiuFLp+B9wIc1ptjWqkipBQyoujuSjRrjYOqf6FfIATtT/3jkbrV25/h92gR5EWTp6n6arZqWpVY6+9RkB386C+RsJH4V6eEBO4hQ9IH/nwxP0OQnMjEdYXsb5i7+WUjDKP50/glKdMqgeefQqSDX11cpq7ELJAsbppEUdkfjMfw2uQ8CIwa5oyVG0v7o2lE+1BV+PWt85MCkA3GVfhP8SMTK9K6kaw+xbjYCj9e2ADPqFWnlRPnoDfk0eXfkkfj6QmTXvklnZE4crKCRo6TMtdQR/QmviXADnpp9YQ0eCfu9RLyGfwKhPWExokIrzrGb1ZZpin/eLm6DX5qUP3x9e74DcXKTZ5WeeQb8EshK4QBMf+7nzbe0Jt/0pQTX/49cs/ViaoXJnW7lojs7gA/zdlNflbLccL7+PHaJfd7yW85j98oCAP1+99n8hO9zndbeWGdr+JcXefnfMwGyYDzZlWmmWLl9fySapf7ufyEY56hLggD9RcHmwTtIMMj84GEhDVQrlyCB2CQf9I3ZIXg0K1PQnT2NzBGbphU7K97QCTQXU/+mftpE8VAtWfwG2lzUM5ISx7Wk3jS7ojmSlvq6epEhd9gHDdpk8yVZndpflH7YaYyNYdlc+JB5cDhytloWdO00RUqBVfJb6sTFPM0tEIKkbX2An4wVvpp/Ki2qbZs4cyTflBuuMmPmxrZ/1P/jlbOPoFfG6LUKYDfTGqt8RsG/DPs4lcM6s4WYTDsGtLTot0klituthLZH+h2eDxvSFsFqiY7b5cjdCv84ISxP8A3DVT8seSXYTLb2Wt+nFJx/Zt45LeuwJJf0ARd7pae54fccjT38RupOqPeD40QCBuiG/xEIyzNPjTqbhRFyzmzNIgdl6D2w+NzVfaGCxQMgQC/7djKYf2u9vGLe7Ye2dvdqmzx+Aak6AHO2+ONBb9Z',
    'IXwpv/SgWQ2KwYP0ToP60oIf+Z5p+5PdGak6avPPV/KrDw6kwZ8Wv38hP8lJd/CDGJK3Kj1hBILpJObhoGLpIZ1Z51EHkdV1jd89WECXOPnJ/94lNPGAL1jrTH9kd0bdEhH7uy9bop7Qozni1xyce4Tq6oZR+Rfy6/cYTF0F1GQYoSj0iUAvBykxIyYlPykBHcW7vpLMnMbTq4s3wBOWhYCq+ipvK8b2N7stCVXhUL5Sjl+P8m7b9EBReYgS5hE8HvwZ/IDgC/nd56f44Vmu69CkPuCH9jeXWxISwdP4PeBtOTckv50X80sEZcFaHHgu3isoDqnWus0PvlIOmlVGZ8X6Jno3gd9a8ityONV+95P6PL9yS8It524VyU1+2fSa+DC4O85Ey3GP+QX1lyf5FQRP43dX1mf4zfv4rVBNHWjKZpl/ImTbe9bnn7+pPtBO2/oouPsGv4PtBy1U5+I2UkGQqqMUtTCPKw6Sn4dUZQO/eL4xmLwCL406wDUipD3IdPbUTLCNEb0loYTQYYVt9SXTu23hg0DymMld3vmQ3872ezEfohjskIg6ghK1hv+1Ub/Zr+zRHlrk1qAGWgAsJlCQ/cGG4RQfFUlWVUtqBHvcPEEpt23rS5/ZZ0CNEvyrU87hZwiewS9bX5Xf1M9vfY5fLR/d5kcKuW1VXRS/8c6Rep6fzQiVsIpSJgqHElhVF9UD2+HMBi7XNADlYHXfcuet5KCKHz7zgQ/KFIyR110o1DuG0SOffJY2kNE0Fzb5SUzGeeYpHGfwC2ILFmiq0TrWKjpOQXa3B2dRYGzsIbdwzYX7SYNFe2LVO35wGcWoSGwcRpY8q4Z/2SlOGyx0adKHD2M+PUpAfN+/gp+K+VP87ssmv+r8W8tvPYtfkrvqNGyIrY/fuq0v8yOAJ40fBYjUarJRFdoRBHTFhjlB3ZJarstyb1wlUgGo3F6h8IMIwn/nPh4GQLGt9OfdoVlTU1jRz7LdbpdOZfBShdfmHH4Ysj6Q3N0CxUrnzN3d3NJycCINSQeqi+qgEUFqTuIlM8cfPmN+tC3apEaP6rMyaAyhnEtQdpJtWl8KkOtpmR987+a3MaGB09/Nb2z4O1Vp8Il7pSs7uCMEKPwU4HP5JcnzDK3qoi7Oe9c8JMMPqzBn8SvE8IMauySVk1JlR5OtwpML4otVV9RiIxNkfvbctvZke8IiRHnwBL0+QM6M5YX90/dtNxijF+x4ilWD6Sp0spMerBpxhS3CQTU6QIwUlPTVdzhcxBOi3uIXEaRkcMh5Ia4S7aYG66KxukU6kGE8utCBbzSjb2AZAT9qtEWa6Yc39vOD5uA+flC928UPFoss+EWGWU1SJYpKGvwypsrY0L3fi9fwywD/u1N29l/LFqj4NT3QriXErd8iF4UTcJdBIZNlL74bVIR3p7YnaeTc/SwCqCaqf9kEkKVTZfeuWRB67HsG28jDZm/ALxE0KY/4MTk9DrGHn2LGUjTdvoBfsskO84v4pYGzF/CjhXPTE65Q3yR2hiCU8FTGF/rmaQN63RbxwK7ym6P94XFg6fEH0dGCTq6C1EiWCrIXZYeyqO96r3Kzch5N4Bfanxu8g0EiWIQAe2a0z+H9XvKT/FI6ncHRpcUvKgHNwKAEk49IPLfSRUWcDT8shbPP+HaIO/FxxobPfyN+bgwGyKkGyI/kBxWa4/zm+0v4wYMw/7SNJTVUaz1+maBe58rxI6H1mGr8OlY4V/5qulBup0qqmJU2oKLXEx7VRztncSZBxwbqa7h28+vzHwShtkPuq5CEmnG68q4Z4MFtAT/RM82mrjU7mn0i0IEaKXsHv6Z00hvN8MNewUd089sT9nF+8zT9Sn57TFBp60X8oPcM8pirz8o45/L3mA4q6j9TGeeyCNYGv6BNUGjW8YPDO7TWZseZazss15rfCRDCf039BTDgf6030B0qOLprInaOX/oj4zUVfu1CT7pjiw2UZPRvW6wFpr7sSQcF8cgXbQSkHUnS504LxA6tP34zdYL2pe0sfsr6sBr3an69a2JRQhCF3j2amBT8GAHcRLBM+WdHbJifvBtb/Ohbke/q8b++9ElQ7LYj70fFH8iIt77xQBE47ss/fy4/kv70PcuvtL7xSCV0d/nXxxCSchWxelRtL45HJM5x2uoNPJgWf0cdUZx7GuTgt9OlNx9EfydAkjsqE5rApNQjddCd/HqEXsSCnXjuYZkGRslxifjVpmTNix4PLmSDX8VRsSd1oHLzLKoa03+8sB7GnZfBnUwnxl5+D+328vMekQ354wcXVoNQyxg7fjsBvoof+YcofFI20OQLU0wAncJdwuWfANSMIVUJVorDkJ6IEIpFFK4iCfk8JZidZGrvA6/pJA+aNqqgqdcMdkQ0hx+PekH+SXVbU/pRdzXMH3kAEyXq+1DsEJQiIkViuwemIjK0ZF4VeSc0oVKswdC9FzvBMDcppnpBSpMXiqDHlgFCvyeqhZ6+g9+4p//zCX681EDILy8wwfxwYhBPCLLLFAxqQ7E34ufWxFNBpz/vwE88cjPDrPhJ48rjN5KN6ft4f1ni59aSUPPQZcPa1Z7FpbRoXR+ZcJmGLapzXSguRrEO5DRpgpyP6wCAXjGjhyVygdEvTKsE1Iol6eW3x/zUAxVBDWvWa+CbWxw/WvZhUFsK04RKWSmZ9ovOP/m0XnlwIHq6d7xCUOmVkKmSR+DQDKtKL1CokW0v+QpA82od4NeqDldlPz9rQ1dlYrSyEmPR9kfH1YF5FtZ5ymwXP1p5IkdGJm8OwC+dmCY4nPi53HmbX88khxjgJ/Hz0S5aEXD4kfFcghx0HK0NyeJVvDadYJMN2uliRX7g+er4G1r70rCp8UuGDwtQJFCM/3GHCowfJ2+PDyjUTt/mGSHASojd/DrNzxbbpKxruYSp4qduoOxuZSvDdavVElgDrA/Bq83JoklaBtZ0/nUhv42QGldj8wOuEInMjzAlfvhGUeD2cb5sCrUT8isrSx5gq+7fbX+XehhKnuWn88B5Uut1DKpEK9bTuQzlAoHDKtf180svxhWiENjfOlztU7T9UYLr/GLzCyq7DuCn8pPabcBPCv85TCyrZg75yc7dA1dgaL1du/7qcBlU3pr4TcQvyDuJny19p9nan12PCV42FknwXuuLGiwWYMspvDv/7MtAj/JLs88hQlSbJH7D4O3PtBB4fUiq3uDHZebTYH8d/PJbIa/ANFv74yI5Pw/yepV/bvGrWd+b8YNPpSZdf4HJsxAnXYNJKij58XqceukjMVG0v0vW54MOFYIZA/Er7a+ef1Jbg7PEyP50vq2+2AC78Ul3gVVw/7YCxePuo07WmBrujS6JQKT/E/mZn7JQQXo+1UBD+6MaJi2yS5kovfFw9oIneesOpGvsb5oMPxjXnygquDPdoB6W/cYNP6jA0DvBGflgFmTCFJZKaVtfoeA9/LgWj3+Ms/qyzKGFn8xPoqT5zayldZBM1Nkf5Z8D12zywdmUf138Jrb6lfiZ+ousqs0l4Sr9B01+TeuLFNw1FPF41n91yu4dG1Xvp5SALv8qJnRKBxphHChPRKhB+SftByn/GCuJn+jgBN8jKmVXbj9i+NCY0M9TdeVUmZnjChlIc1FBQBdUQrd3B3wVv9SzJOAUQekXLIoiihJVV2i3lEUtWaUsKtlErkCkYxdTZGEHiWkShrtulDKsuss0BUR1TXofOP80/Hw4arXlJP4nSP5GpheqtwPh+/Hjsoz4KfUaobbYAEMR4E0BtgKFmd3ZqpPfQAzzcAfa2sh1W2d/Yf6Z+HEhucreEXgHvg5cAarzA4afz48Iqr4zXQslVLlLkkbW1c1aE0GNkYfjxaFJxgKpcJ1plZFqpTOa5oJ4dEOQ0bneBe6cIX5SnI+8eC+zVm1HCEk1VWWjtgrBL+CX5CoyTZpfTiFN0tTDyviQto3McJ/5SQS5RgIHCXT31Esu+rgehOuYr5of594pqrygpIr5/S4F8boyvxV3RXP2Nwbth16Ar6u/fE9+lNVSiZUixKVWkXtnfnwLxBwmT6lNYIYy/2S7pQy0za8B8Fx+hEhDMH39koOq6loiSPzazJzvc/qAWyQHZX6N',
    'vJM9qGrC0QvTKH+x7UG9SrIIIS1er+o6vBGM20opW/bWluxVgP38OvD9bn566TrmJ0Wk4aeOD0MHvyrAU/iJel2FE+YgmfoLJH/SPlypU40O7+GnFiko8k+YIVFxkwgP0n34kvk05lp+2Y2BESB23FcJPal68wgZ2Qz5bUitFlryg3AP2B/TIzs0h/3CRQ68ciWrln/SDRCcJIKPk9C5ArZXVDFLf9SAX+B8FPSUpKsesRa7S2GnjsDHBdypIBVZsr44/9wEWDnezW8T4G/kZ5f7fISdO+IVP9xMwvPbbX9VAwz4xflnf/1Tp/7RDhRqVX5mTwc5EfILdnNIoboclPZYlfpovf8Muunld33AhtjxumZlPNJUpnGU9vug2+/Eb4S2CKxw3ykVt5hO89vkp2xP14UzSykYZQUFa3NKk3POlJTk6j8xq/KjzoBMMH1wZYYcBqGgDfsDSn6FdybzkzXpwpcBbwjtT9p/4CnSw4+NAQ0wReCqohfzKwHe//gRv3u8x2jEb1XjJ4IUrsDjvfzGXn5xHtrlOwWIbC1tUXSvuh561YdZyj4tww8OIOByXhrmoNKZpk5X2wzQvtctHkfQ7rOdl1/fciFVHnS2H3RQ9ZWho/IihTEYYI6LWnslLOwO1V/UozTBCj/UlOd3gck9mmLq63D8tLIG2PkPbweAwm/gnuvFudfHJKmBMwZTAWkdzy5+1Glj+mzwF/PrrLygYm/RwV77+zJ+efSbACldML8V+Q1WkB+PDSy6Kl9BWOen12Dt4XeqEL9bcDAu/0qTbPPjYg4iD0nnPZBAKVcjip4hOGGrPP8VfQOSa7nBsDpvG1Xu7EzFkR8OrExh0vzMwp3Uw0TRDTPlPi79dfpgckvS2rJcg7wzbEF09p/ZhGeRRdi1BQZSqqHwkWUc3l+wBFacNa3phvUAAGrHFBuZ6tmbIft+LrojoOdKxQ/pXUt+Fel6p87npzJE9gVNQ/KB/fEtUAxqWvi57uRHlZVClV/DT5vfa/iV0XncJluRmcOanJshzQoaxK06eQdmz2jhNxt+7ufl8T4MNBQ70+wk+lRj+3pVLkVBejSdaFTXYnGp6I5T5EHQt+Cz6t6fH+R/zE+M0Tpce//rxG9gV4hZOTtJlabCz4wkePmh/NR5PT901PlnRaRyE/PLuBZX5A3LsqgibS3s73KZlSsSOxsW7iquQa83v7E0ClBp1CR/sRD7mYSaqIrrAcXZhyfyswZ2vTZvsX2kI7Q5mB8uiIT8ZsWP7Q/45cle1yszyZVMbgFi/9WEZwbKPwsUyFHsThGpbHTueo9kDPcwwY1i8GYvQw+jt+SXlKz4afvj8i/kR8CoBT/ALwiL7G8Im3/Z8D4Yx0/nFzyMDu1NQlACGfuz5V/AjzNJ7mOs2B+1KgYAwKrnTJP5qTzR8BPfmuAVOEKud8En4ofNdi6Wuvltzx+TYaI9UbfrshptTK7+eSV+lwFnBNFkvZWdttGXF1sQ1O6bdf3FFICLLvCmDzUj0TIxWKvrM/ey8EroEC79mB+8WNL6KppgKpqPrx1ReQU/kKz1q65/XvOMIKmSorN75rZSCx7aD2x5w2r5+d0WfxG/frtvilukzmVMil82Md1/RvHOKPGSBy4wPJ4fhOhXTTEbK+WZk177ZfzgJjXxCPg1Fw06RSuRqNonPiT3Mv9np1zP5kcdVPLS4DelHqlpgImxx/yQaiXIbyB++eoL9b1INUWvIYPfyO6yt4VS/QctGTISMYkuE9zwJt2riIYm9RnFT4/PdfNzT/kUfqJcWjgCxupSzxHxc11vF5EikCwmz/xG/BTAM/gFz+1Eyk7WcZ/nHGZQ5FcEkx7ggoKe8SUMQy69HibxER0zPx77ojBNy6EcF56juuoJwoPcJIUDTK6B/iZ+kcvK7+X3nMx+IAIUgF/8ysiL8ANHiazm8gVQnmgBPq1x0vlU5p86jrNxjVG3qW0teMzyKD9s0zWa1Elex29vns/KJpEXuDKQxMsmkbUkQpVrA37gI+0PlOL4+T6XSYdaPDqFefQtRz1Uz6RvIb/rb+Fn884mv0HWQJu1W0bmJyNV/OiBnDVey68AeBq/vXFNn0preoE7ZuJ8CCHHsntaX7r5Vfb6DfilqA084TbzUyNUZoUDvkt9f0Ir8tXkAQprxO8Lyj8MyfOj7wE/9IT3/CoVoMj+SnzOdx6Vn/jlybW4WsGs10yYaUEDcsvVQ/4n8ov19Yv53e9ldtngl4cseKBQ2x+t2DWsehzxp/Kr3pJPlIqvSkYGBYFZAjKqf/LWgApfM2SzrN6HX4FUr4E2X8j+qCcVS0McPH4BP6PCU/h1LCtDRW4D+SOL9xOSnF717gDK5HBGIdxZNhK4/aDo1fHll4H7PpN8jDJVD2xuEfubLrigCOWfssqXGOEer0CjtI5rnO538ZuhDnvrAPhW/FoVl5CfWwNtEfvL/MgXkQvHb8MvsUshdG4y0cxwUdlVfpob0qNl40N+ujlt+Am+oNsS+SmCH7BSBOai+SJXf1kp/1xL+6s0Abqkp+lhFJ/GbcZd+SeDO7DPUhBh03MdsoQDbqV/dZ3ut5J6D/KDKekGVoUfPCIN+U9YfxlHaSG4+svAs/hWXhuYPp7p1Z83C8/Zqn0/P5EzAH4CP5N3bvDLLjfMT3JItQYa8aNpfeu35XcCwFlX/81e40IMLghPATSVI1JQKvfcbLOr8i/Z3+PXByzANulheuS3XAYuF8kPqsg/j+uj7e2VJNb5MX6H9ho08nJ+jXpnyC//RH7a8ZeIZacbdin9fH4VhR/kt8sEo3RtKneGDk6TYQYEFAlNr6vDzPlfz9n/jFbJ0mugXajVIIvCcv4pXTJb9Jp4t26uqfswv7y4YZ8ZlvdmZVUWqpO5mMLvKkWhw1mOvXfjs/xybND+lB8U1jPZbwbOTugHbD34d6tBn9y42SmaGynH+WG4XQ16f+TF/Dryzga/JNqNhmci8tADrjBqFqgcXsrPa/k0fkc2/eQ/ugJZVA8v5fgCXaPXJSjpNYyv3LF60qsXjB/UbTDpe3hNEn0rpMFJM9nhaR7ur4weoZKrwT7Nb2dl1CRDNwECfu6gGfP27XHq91TGZ1YvWAp+OGpOI/r570fod8H8Gr0Nm6PvG/WTPt95lv3213j8HoAv56d7XH4Kv1LBp/LrBwhpdT8p8Q6j4Wdhoer1Iba+WL15TS3Nj7/RsiNZPiq+M+pQsICMSK8eGrK9nQ5chfMfTuG3wwJNOi2PhtYmWptMX2/KKJBqxcXxU40+Q+yDAnO3T5PiXXmESlckyUtkWz127Rw4FCt3J795ZwZdE5NOy6OQ3fxaQ0U/lF+HQOR3VnBr0kh81k7rHI7cmoO61/Ne1/CjGVJOXcCsU70/OH/sIm6e1QljYWJ6VVpqRa2c43fyODgipQTXJWtJbzOiwSertHWuzY/zzl/F7z86pRW3/Mxb7wadBgIdCOt90g9qgMkAIDbmwfgUiHTYtteWJVdfeaMcZPf4NLw/qJbrstAgS9XJ2Sa4gdbx08Bu7QC6+VXzT3jcVMmmSZYFqlaGBUSsyq9yQvEDC8nGJ47ttAW0a/4DvwmXt4srmh88quzPBvzgv5o33bCTTdN0/FJQsH4VqzUOoptf9cnErw3wtfzuKsf747ePHz+0WYcBfgRgnq/CL/33Ex7wR1jv4/5QeCzknVKzvAJU4CdF2AL8rPiwmd/V55nt/JO0sAGp0Jt85yBcDnrj617LL+/gs2GB8qZm5z/Rgl+ytcVPFX9EL+FTg4lR72huP3h+uRw0l2l+RFCmTLswQakoQcVjv0xTQVD4GVXy115+40b9BXZgalvgMX62jx/0O+RJt8Dvni+x/AblHQ3DBAsdFfkO/GTNVqtK/vosPyj7aE5om1+l6SvWgn/lZ+a3rrLznltliZjQGgbTANuPifsKrwE0qe2kcYmt/JZ4fmpeb1jvFHouEc0ctG9o3tKrFkm65d6df27aX5LGRj35frMlChkMr1Dt8ULhpX2+ilXO7ubnki5GfoMsCZN/5jdBwQ5XYfqAxzJBV8vRMYREqbg2re8gv0erzIQK+tNHzss/k9Rb8U/yU6vUaQf3',
    '+8XY38KbuvEySzBanr1vL8PKq4J+E3636QC/YdjFr6guhaKTzKvA2xIlqH0Cv2I31FWQGX7DoBCtvBfxgCvDbNrf8kEP3Z2DbpZ+fZ0zrgS0fS8lvYjfEPPbfGj+utGLplRVUYqXy0Xbn6ZT+6noXgQ1eiHJpRG/6QP2bpm1S2qwWE/Q7yJZXoVjb+eaDugmeVtJDiTC94b8SpPzIhkn+f/x0VWBXOWqH8qvkn9WHraHn07vtZItlQO1pv45XFUtctCNiwxmGqwNku8fOZOF5R9EP3/9SOOiqhOVykCOkC2jsVgAV55T8k+r3FvjfUAJUD3DrwlwH788IWECjz3JBa/TID+gcaHyz4mqqmxqFzQ/ZY2rs79fzA8eI+2/rQzULLpRbmbDisQJCRPxE7Np259MrSQnzou2QawHrco7fta7q04fiqXNP6uuL2nGEu96jXHB1Q+yAOcj/LoG5c7h12d/rsKWflaa9OmNT/aHiyAr87tejP0hoHxV6pdZxf5WXESSSjwoSSkXHWQFPLGl6UO9RdQBDn3evEiGjfHAcRmGQbYdo98m6W0QYQujok1lkmfz6y4BN/nh34H5LcRPqpvkJs380MAGWm4QtZsv9u2HU/jp3Fu2raLfJuktxXwhPw7utuVRr/MgvHHi9aucq6DSkBRmuXPFMLjM0qOWtc1XyvbBK1dCdQXW8sORIM0PlsiDFmBRA8UD8oZgvsmVo3TAFFzMLy7PlrKK+fiVlOnHTC5mJd1n+LlXihb4rQPMd6iOazIyZ4XiQT9T9WXFisd0v+dyhktAmBKYy7QrnJHt9gRWzjuvrrJD/JRXt1//Wvgpgur6eJMXtj9d+dgu/2QXBVGpo2Vo5p8BqlC+jh9K/jLdJ11PGJhfkiueyYsn5ZqN8u0cYMd2LWfwkzx6oLxblX9vzs/JrTOe4oNNegh7Pi8X3mABtDah8akBdLiWQHA5DCfV5JemwNMzoA8mo2Pj+GlRWxEPqqsdD6Q0yvLngXa2RpxuN89PbQuWpZdfB5Yd/PL6E6Y7RgjKkLnx1qzSs/xGoSf8qhyxlZAekAs5WX++5GcIcnxVbTjbvba/iQbXINGBZhw/yLskB7tcAn5Wvg0/ovce/HCDA7MjDO/aSNnpt+MHbYLNC3O8RR2QtmL+n+FH9NDdjPBBdyUxBH5LN78cHIHMssGP45x4RfbneoM2u2QqvSt+09uG9PLrWZ7k9ip+9zuBehN+LfujXQqG78ZvvHV0A4Lk/FNL2I6nHPIuU7jMJGk1swtrLvkY0YN8scEvX13yC2aG8tOL86o+O43DoDp4cv+L1kahmY5Rw9Pyz0uHWXV0t6IU1TlaRSeQ+91wckPimh/Y40Xz2yj/HMxLZH/UfoiqoAAMqqEDtznpKyZVEh1rwi7Z7FR6U/yUDfFtvfx6csVX8EtZ5xvzw01CRmYHnWjQMnTUjvAbt/iN5BadxffUoIrSZweV/vxz1HPfheFD054erA3C+pO9wWdZuFdOImBispdfWP5V+OW3DbLNrBwGNuaSD/uFuxRhftJgFHVKXvzV+YTlx1VwS48HUvqIlIVti3qpKNaipzdrMwN+qs0PXaikYGV9+/jl8D7MPqDSj4BbbaqRJs1SJoJrIs86gyZ5NCDcESRrczr8npJBnvzywvUvKnQuv/sdZlD/an7BwgVH+f0/uUmMUA=='
  ].join(''),
  wide: [
    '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'
  ].join('')
};
const BASE_SUM = { home: 3770616, wide: 3530770 };
function b64ToU8(s) {
  const T = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  const rev = {};
  for (let i = 0; i < T.length; i++) rev[T[i]] = i;
  let len = s.length;
  while (len > 0 && s[len - 1] === '=') len--;
  const out = new Uint8Array(Math.floor(len * 6 / 8));
  let acc = 0, bits = 0, op = 0;
  for (let i = 0; i < len; i++) {
    const v = rev[s[i]];
    if (v === undefined) continue;
    acc = (acc << 6) | v; bits += 6;
    if (bits >= 8) { bits -= 8; out[op++] = (acc >> bits) & 0xff; }
  }
  return out.subarray(0, op);
}

export default {
  data: {
    build: 'odk-b19',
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
    svTop: 0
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
  // Furthest the combo column may scroll (content height
  // minus the 338 px view), recomputed by syncDisplay.
  comboMaxScroll: 0,
  cFIdx: 0,
  // odk-b13: until the wearer taps, the combo radar starts
  // on the +10 min forecast (same default as rdr-b13).
  _cDefPending: true,
  // odk-b19: a real rain frame has been displayed in the
  // combo (canvas or PNG). Until then the combo's Kyoto
  // stage paints the embedded wide base map instead.
  _cRealPainted: false,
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
  zLastFetch: 0,
  zPosAt: 0,
  zHeadBase: '在線 読込中...',
  zReloadUntil: 0,
  zReloadTimer: null,
  zRetryTimer: null,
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
  // (zai-b35) Failure retry: one extra reload RETRY_MS after a
  // failed load. The retry chains while loads keep failing (each
  // failure schedules the next one) and is cancelled by the next
  // success or when the auto-reload window ends. A failure
  // replaces a still-pending retry rather than dropping its own:
  // otherwise a retry that comes due in the same instant as a
  // regular tick would be swallowed by the reload guard and the
  // chain would silently break back to the 90-second cadence.
  zScheduleRetry() {
    if (!this.zAutoActive()) return;
    if (typeof setTimeout === 'undefined') return;
    this.zClearRetry();
    this.zRetryTimer = setTimeout(() => {
      this.zRetryTimer = null;
      if (this.zAutoActive()) this.zFetchData();
    }, RETRY_MS);
  },
  zClearRetry() {
    if (this.zRetryTimer != null && typeof clearTimeout !== 'undefined') {
      clearTimeout(this.zRetryTimer);
    }
    this.zRetryTimer = null;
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
    const now = Date.now();
    if (now - this.zLastFetch < RELOAD_GUARD_MS) return;
    this.zLastFetch = now;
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
// rdr-b16: the Kyoto Station base maps, embedded (user
// design 2026-12-06: the first display must not feel like
// waiting, so it is map-only, no rain, no network).
// BASE_B64 holds the green channel of the listener's
// base_home.png (near z12) and base_wide.png (z11), zlib
// level 6, base64 in chunks. Decoded with b64ToU8 +
// inflateZlib and expanded like a frame. BASE_SUM is the
// inflated bytes' sum (uint32); a mismatch (a mangled
// copy) makes basePix() return null and the page falls
// back to the listener's base PNG, i.e. b15 behaviour.
// Regenerate from the listener's current base PNGs if
// the Kyoto base rendering ever changes.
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
  rBasePixCache: {},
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
        // rdr-b16 cold open: the embedded Kyoto base map on
        // the canvas — no network at all. Scale taps swap
        // between the two embedded zooms; the chosen zoom
        // carries over to the here set when it lands.
        const im = this.rBasePix(v.key);
        if (im) {
          const ctx = this.rEnsureCtx();
          if (ctx) {
            ctx.putImageData(im, 0, 0);
            if (this.data.cvClass !== 'cv') this.setData({ cvClass: 'cv', imgClass: 'radar gone2' });
            this.setData({ status: v.label + ' の地図（作成中…）' + this.rProbeText() });
            return;
          }
        }
        // Embed unavailable: the b15 listener-PNG stage.
        this.setData({
          imgSrc: this.rBase + 'base_' + v.key + '.png',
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
  // rdr-b16: decode an embedded Kyoto base map to
  // ImageData (cached per view). null when the embed is
  // missing or fails its checksum.
  rBasePix(viewKey) {
    if (this.rBasePixCache[viewKey] !== undefined) return this.rBasePixCache[viewKey];
    let im = null;
    try {
      const b64 = BASE_B64[viewKey];
      if (b64) {
        const gray = inflateZlib(b64ToU8(b64), 448 * 286);
        if (gray && gray.length === 448 * 286) {
          let sum = 0;
          for (let i = 0; i < gray.length; i++) sum = (sum + gray[i]) >>> 0;
          if (sum === BASE_SUM[viewKey]) im = this.rExpandFrame(gray);
        }
      }
    } catch (e) { im = null; }
    this.rBasePixCache[viewKey] = im;
    return im;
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
  },
  onUnload() {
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
  syncDisplay() {
    const patch = { head: '', status: '', hint: '', imgSrc: '', foot: '', svTop: this.svTopVal, imgClass: 'radar', cvClass: 'cv gone2' };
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
      patch.head = this.zHeadText;
      const rs = this.zRenderSingle(this.zParsedTrains());
      // The footer sits in the .foot element (odk-b9, as in
      // zai-b42); the '' slots below the single lines collapse
      // via their bound classes, so nothing pushes it down.
      // odk-b14 (user request 2026-12-01): the combo footer
      // also carries the odekake build, at the same .foot
      // position where zaisen mode shows its build.
      const footText = [this.zClockText, this.zFootText, this.data.build].filter(Boolean).join(' ');
      for (let k = 0; k < 14 && k < rs.lines.length; k++) patch['L' + k] = rs.lines[k];
      patch.foot = footText;
      patch.status = this.rComboStatusText;
      patch.hint = 'タップ: 移動 / スワイプ: 予測 / 往復: モード切替';
      patch.imgSrc = this.rComboImgSrc;
      if (this.rComboCanvasOn) { patch.cvClass = 'cv'; patch.imgClass = 'radar gone2'; }
      // odk-b10: measure the composed column so stepScroll
      // can clamp at the content end — the bottom of the
      // radar image must never scroll above the bottom of
      // the screen. Heights: head 19+3, line 20/row, foot
      // 17/row + 3 margin, status 22, hint 16, image
      // 286 + 8 margin. Wrapped rows are estimated from
      // character widths (full-width = font size,
      // half-width = ~0.55x).
      let hgt = 22 + 22 + 16 + ((patch.imgSrc || this.rComboCanvasOn) ? 294 : 0);
      for (let k = 0; k < 14; k++) if (patch['L' + k]) hgt += 20 * this.estRows(patch['L' + k], 19);
      if (patch.foot) hgt += 3 + 17 * this.estRows(patch.foot, 15);
      this.comboMaxScroll = Math.max(0, hgt - 338);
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
  },
  // Rough wrapped-row count for a text at a given font
  // size in the 448 px column (odk-b10, for the combo
  // scroll measurement).
  estRows(text, fontPx) {
    let w = 0;
    for (let i = 0; i < text.length; i++) w += text.charCodeAt(i) > 0xFF ? fontPx : fontPx * 0.55;
    return Math.max(1, Math.ceil(w / 448));
  },
  // Combo scrolling (odk-b10; driven by the tap since
  // odk-b17 — the swipes step the forecast now): one step
  // scrolls about half the view (169 px of the 338 px
  // scroll-view), clamped to the measured content end so
  // the display never scrolls past its bottom.
  stepScroll(down) {
    let v = this.svTopVal + (down ? 169 : -169);
    if (v < 0) v = 0;
    if (v > this.comboMaxScroll) v = this.comboMaxScroll;
    this.svTopVal = v;
    this.setData({ svTop: v });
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
  // (home -> 京都駅・広域, here -> 現在地・広域), forecast
  // offsets limited to 0/+5/+10/+20/+30 (user spec: the
  // combo cycle stops at +30, so the +45/+60 frames the
  // listener also serves stay radar-mode-only; +20 joined
  // in odk-b17 when the listener added it). Mirrors
  // rApplyView's readiness handling.
  rComboFrames() {
    const list = this.rFrames.filter(f => f.off === 0 || f.off === 5 || f.off === 10 || f.off === 20 || f.off === 30);
    return list.length ? list : this.rFrames;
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
  // Combo tap (odk-b17): scrolls half a screen down, like
  // the old down-swipe; at the bottom it returns to the
  // top. With the current content height one tap toggles
  // between the top and the bottom.
  tapScroll() {
    if (this.svTopVal >= this.comboMaxScroll) {
      this.svTopVal = 0;
      this.setData({ svTop: 0 });
    } else {
      this.stepScroll(true);
    }
  },
  rComboView() {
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
      // odk-b19 (rdr-b16 port): in the Kyoto stage, before
      // any real frame, the combo paints the EMBEDDED wide
      // base map on its canvas — no network at all. After a
      // real frame the keep-frame branch below takes over
      // (a BACK reload must not swap back to the base map).
      if (this.rMode === 'home' && !this._cRealPainted) {
        const bim = this.rBasePix('wide');
        if (bim) {
          const bctx = this.rEnsureCtx();
          if (bctx) {
            bctx.putImageData(bim, 0, 0);
            this.rComboCanvasOn = true;
            this.rComboStatusText = label + ' の地図（作成中…）' + this.rProbeText();
            return;
          }
        }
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
        return;
      }
      this.rPixFail[ckey] = true;
    }
    if (im && this._oMode !== 'combo') {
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
    <text class="sub">{{ status }}</text>
    <text class="hint">{{ hint }}</text>
    <image class="{{ imgClass }}" src="{{ imgSrc }}"></image>
    <canvas id="cv" width="448" height="286" class="{{ cvClass }}"></canvas>
    </scroll-view>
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

.gone2 {
  width: 0;
  height: 0;
  margin: 0;
  font-size: 0;
  line-height: 0;
}
</style>
