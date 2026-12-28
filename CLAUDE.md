# CLAUDE.md

Guidance for Claude Code when working in this repository.

## Working agreements (set by the user — always follow)

- **Ask, don't assume.** If a requirement or behavior is unclear, ask the
  user (multiple choice, recommended option first). Record every answer in
  [Product decisions](#product-decisions) so it is never asked again. Small
  technical choices may be made without asking, but name them in the step
  report and list them under
  [Implementation choices](#implementation-choices-made-by-claude).
- **Show mockups before building any new look** (2–6 labelled concepts,
  then one confirmation mockup), using the user's real data when available.
- **Never commit or push.** Git is initialized; the user makes all commits.
  When a piece of work is done, stop and tell the user what changed and how
  it was verified, so they can commit; continue only when they say so.
- **No status list here** (the user, 2026-11-30): don't record steps or
  their progress in this file; git history has them. Decisions, choices
  and gotchas still go in their sections.
- **Always use the latest versions** of Flutter and every package. Check
  pub.dev when adding or touching dependencies.
- **Keep `README.md` and `CLAUDE.md` updated with every change.** README is
  for humans using the repo (features, setup, platforms, hosting); CLAUDE.md
  holds rules, decisions, architecture and gotchas.

## Commands

```bash
flutter pub get
flutter analyze                 # must report "No issues found!"
dart format lib test tool       # the code is fully formatted; keep it so
flutter test                    # unit + widget tests (test/ only)
flutter run -d chrome           # or windows, an emulator, … (on web,
                                # web_dev_config.yaml proxies /yahoo/)
flutter build web               # and: windows, apk --debug (see Platforms)
flutter build apk --release --split-per-abi   # Android release APKs, one
                                # per ABI (debug-signed for now, see Android)
flutter test tool/app_icon/generate_app_icon_test.dart   # redraw icon sources
dart run flutter_launcher_icons                          # then make all icons
```

## Platforms

All six are scaffolded (Android, iOS, web, Windows, macOS, Linux). This
Windows machine builds and runs Android, web and Windows; iOS, macOS and
Linux code can't be compiled here, so change it carefully and say so in the
step report.

- App id `com.example.just_utilities` everywhere (Android namespace, iOS and
  macOS bundle ids, Linux application id); display name "Just Utilities"
  (Android label, iOS `CFBundleDisplayName`, macOS `PRODUCT_NAME`, Windows
  window title and `Runner.rc`, Linux window title, web title and manifest).
- Web uses path URLs (`usePathUrlStrategy()` in `main.dart`), so the web
  server must answer unknown paths with `index.html` (README has the nginx
  config).
- Android release APKs (`--split-per-abi`): `app-armeabi-v7a-release.apk`,
  `app-arm64-v8a-release.apk` and `app-x86_64-release.apk` in
  `build/app/outputs/flutter-apk/`, with version codes 1000 × ABI + the
  pubspec's build number (1001, 2001, 4001 for 0.1.0+1). minSdk 24,
  targetSdk 36. Checked 2026-12-27: the x86_64 one updates 0.1.0 on the
  emulator and keeps its data (a version 1 database), and share_plus and
  file_picker work in the shrunk release code.
- Permissions: Android's INTERNET is in the **main** manifest (Flutter
  puts it only in debug/profile); macOS's sandbox entitlements (both
  files) have `network.client` and `files.user-selected.read-only`. iOS,
  Windows, Linux and web need none.

## Tech stack and API gotchas

Versions resolved on 2026-12-27 (Flutter 3.50.1, Dart 3.14.0):

| Package | Version | Notes |
| --- | --- | --- |
| material_ui | 1.14 | **Import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`.** Material moved out of the framework in Flutter 3.47; go_router already uses `material_ui`, and mixing both gives two different `ThemeData` types. Theme classes are the `…ThemeData` ones (`CardThemeData`, `InputDecorationThemeData`). Current APIs: radio tiles go inside a `RadioGroup` (their own `groupValue`/`onChanged` are deprecated), `DropdownButtonFormField(initialValue:)`, and `ReorderableListView(onReorderItem:)`, whose target index already allows for the moved item (`onReorder` is deprecated). Since 1.12 dialogs and sheets dim what's behind them with `ColorScheme.scrim` at 32% (black at 54% before). |
| flutter_riverpod | 3.5 | No code generation. `Notifier`/`NotifierProvider`; values loaded before `runApp` are provided with `overrideWithValue`. **Providers nobody listens to are paused**, and `container.read(p.future)` doesn't listen, so a stream provider read that way never gets a value: listen first (see `value()` in `test/stocks/price_refresh_test.dart`). Less common types (`ProviderListenable`) come from `package:flutter_riverpod/misc.dart`. `ref.mounted` after awaits in notifiers. A `Provider` notifies only when its new value `!=` the old one, so `ref.invalidateSelf()` / `ref.invalidate` are cheap when nothing changed. Family keys need value equality (`ChartScope` overrides `==`; records have it). **A provider that throws is retried by itself** (up to 10 times, with backoff): `retry: (_, _) => null` turns that off where a failure should show at once with "Try again" (`ecbRatesOnProvider`), which also leaves no retry timer pending in a widget test. |
| go_router | 18.2 | Every screen is nested under `/` (see Routing). |
| shared_preferences | 2.5 | `SharedPreferencesWithCache` with an allow-list of keys. Tests use `InMemorySharedPreferencesAsync` from `shared_preferences_platform_interface` (dev dependency). |
| sembast / sembast_web | 3.10 / 2.4 | `sembast_io` on native, `sembast_web` (IndexedDB) on web, picked by a conditional import on `dart.library.js_interop` (`services/database/`). **Only `services/database/` imports sembast**: everything else uses its `AppDatabase` interface. Tests open in-memory databases with `MemoryDatabases` (sembast's memory factory). A deleted int key can be handed to the next new record, so delete dependent records in the same transaction. NaN and infinite numbers are refused with an `ArgumentError` (since 3.10.2; they aren't JSON). |
| path_provider, path | 2.1 / 1.9 | The database file is in the app support directory. |
| http | 1.7 | Yahoo Finance and Frankfurter. Tests use `MockClient` (`test/support/fake_yahoo.dart`). |
| intl | 0.20 | Numbers in the device region's format (`NumberFormat.simpleCurrency`, percent, decimal with `turnOffGrouping` for form fields), dates with `'en_US'` (built in, needs no `initializeDateFormatting`). el_GR / sv_SE separate with U+00A0, not a space. |
| fl_chart | 1.3 | `LineChart` for every chart over dates (`ui/widgets/shared/date_line_chart.dart`), `PieChart` for allocation, `BarChart` for Finances' months (`MonthBarChart`; `SideTitleWidget(fitInside: SideTitleFitInsideData.fromTitleMeta(meta))` keeps the end labels inside). It imports `package:flutter/material.dart` only in its candlestick chart, which the app doesn't use. `SideTitles(minIncluded: false, maxIncluded: false)` drops the labels at the axis ends, which crowd the regular ones. |
| share_plus | 13.3 | Backup export: `SharePlus.instance.share(ShareParams(files: [XFile.fromData(bytes, mimeType: …)], fileNameOverrides: [name], sharePositionOrigin: rect))`; iPad and macOS need the origin (the tapped tile). Can't share files on Linux (file_picker's Save dialog there); on web it uses the Web Share API, else downloads. Re-exports `XFile`. |
| file_picker | 13.6 | Backup import: static `FilePicker.pickFile(type:, allowedExtensions:)` → `PlatformFile.readAsBytes()`; `FilePicker.saveFile(fileName:, bytes:)` for Linux's export (its `allowedExtensions` is deprecated: `saveExtensions` in the platform's options). Android filters by MIME type, so phones pick any file and the import checks it. On the web a cancelled pick is known only from the browser's `cancel` event (since 13.6.2): one without it (Safari before 16.4) leaves the Backup card waiting until Settings is opened again. macOS needs `com.apple.security.files.user-selected.read-only` in both entitlements files. |
| uuid | 4.7 | `newUuid()` (`utils/ids.dart`), version 4. |
| flutter_launcher_icons | 0.14.4 | Dev dependency; config in `flutter_launcher_icons.yaml`. Doesn't do Linux (see App icon). |
| flutter_web_plugins | SDK | `usePathUrlStrategy()`; a no-op on other platforms. |

`flutter test` builds the asset bundle first, so every asset declared in
`pubspec.yaml` must exist; that's why the Linux window icon isn't a Flutter
asset (the icon generator, a test, would fail before drawing it).

Never run two `flutter test` at the same time in this folder: they share
the compile cache in `build/test_cache`, so one fails ("Cannot copy file
… cache.dill.track.dill") and the other can hang for good. One run already
tests many files side by side; to split it, give each part its own copy of
the project (without `build/`, `flutter test --no-pub`).

`flutter test --platform chrome` doesn't work on this machine: every suite,
even a trivial one, stalls while loading ("stalled CanvasKit WASM fetch").
Check web behavior in the running app (browser pane) instead. There, the
debug build's engine asserts "ViewInsets cannot be negative" in the console
when the pane's viewport emulation resizes the page; it's the engine's own
debug check, not the app's, and it can swallow the next tap.

Checking on devices from here:
- Android: the AVD `Medium_Tablet` boots headless (`emulator -avd
  Medium_Tablet -no-window -no-audio`) but has no network that way, so
  prices can't be checked on it. `adb` is in `Sdk/platform-tools` (not on
  PATH); Git Bash needs `MSYS_NO_PATHCONV=1` for device paths; drive it
  with `adb shell input tap x y` and `adb exec-out screencap -p`. A file
  pushed to `/sdcard/Download` shows in the system picker after
  `adb shell content call --method scan_volume --uri content://media
  --arg external_primary`.
- Windows: a screen capture (`CopyFromScreen`, `PrintWindow`) shows the
  app's content as white with both renderers, so look at the widget tree
  through the VM service instead (`ext.flutter.debugDumpApp` on a
  `flutter run -d windows` session; a `w` piped into it prints the tree).
  The app's data is in `%APPDATA%\com.example\Just Utilities\`, a folder
  named after `ProductName` in `windows/runner/Runner.rc`: a copy of the
  project with another name there runs on data of its own.
- Web: in the browser pane, `navigator.share` / `canShare` can be stubbed
  to read the exported file, and a file input's `click` replaced to hand
  file_picker a file through `DataTransfer`. While the pane is hidden the
  app can draw up to a second late, so taps sent one after another land on
  a page still sliding in: take a screenshot between them (its coordinates
  also follow the pane's size, which can change while you work). The pane
  clicks with a mouse; a touch is a `PointerEvent` (`pointerType: 'touch'`)
  dispatched on `flutter-view`, with `offsetX` / `offsetY` defined by hand,
  as the emulated viewport scales them. A database of an older version is
  made from this one's by editing its records in IndexedDB
  (`just_utilities.db`: `entry` holds `{store, key, value}`, `info` the
  version), then reloading.

Widget test gotchas:
- `enterText` doesn't pump: pump before anything that depends on the
  rebuild (the purchase form's `PopScope.canPop`).
- A `Text.rich` is found with `find.textContaining(…, findRichText: true)`.
- What a screen reader gets is checked with `isSemantics` (only what's
  given is compared); `containsSemantics` is deprecated. A year of
  Stocks' yearly earnings is a button that says whether it's open.
- Tests reach the database only through `AppDatabase`: `MemoryDatabases`
  (`services/database/memory_databases.dart`) opens in-memory ones, at the
  app's version (`open`) or an older one without migrating (`openAt`).
- `pumpApp` writes numbers the `en_US` way (`numberLocaleProvider`
  override), so tests don't depend on the machine's region.
- `pumpApp` fixes today at 2026-11-28 (`testToday`, overriding
  `todayProvider`), so projections and yearly earnings don't move with the
  calendar. `tall: true` makes the window 800 × 2400: a list builds only
  what's on screen, and the charts and projections are further down.
- When a page has both the charts' Edit button and a ⋮ menu, the menu's
  item is `find.text('Edit').last`.
- A timer started in a `testWidgets` body runs on its fake clock
  (`tester.pump(duration)` fires it), and the test fails if one is still
  pending at the end: dispose a hand-made `ProviderContainer` before the
  body ends. A lifecycle change is sent as a `flutter/lifecycle` platform
  message, as the platform does (`test/core/today_test.dart`).
- `pumpAndSettle` times out while anything animates for good, e.g. an
  indeterminate progress bar behind a dialog that waits for an answer.
- go_router keys a page by its route's pattern (`/cars/:carId/km/:kmId`),
  not its location, so a second `pumpApp` in one test keeps the first
  app's form when both open the same route: give each its own test. A
  test that ends right after opening a page may leave sembast's 0.1 ms
  timer pending: `tester.pump(const Duration(milliseconds: 100))` last.
- Backups go through `pumpApp(backupFiles: FakeBackupFiles(toPick: …))`
  (`test/support/fake_backup_files.dart`), which keeps what's exported
  and gives an import its file. A file "from another device" is made by
  `backupFrom(seed)` (`test/support/backup_seed.dart`: an in-memory
  database filled by `seed`, exported as the app does), inside
  `tester.runAsync` in a widget test.
- `pumpApp` puts Stocks on home (`home: ['stocks']`, saved in its
  database), as a utility's pages lead home while it isn't there; `home:
  null` leaves home as the database has it (a new one: empty).
  `seedVersion1:` first fills a version 1 database, which the app then
  migrates (an update). `utilities:` replaces the list of utilities (a
  made-up second one makes moving tiles testable).
- Screens start with no charts: seed them with `seedCharts(db, scope,
  kinds)` (`test/support/stocks_seed.dart`).
- Finances' tests open it with `home: ['finances']` and `location:
  '/finances'`, seeded by `seedFinances()` (`test/support/finances_seed.dart`:
  made-up months, SEK on the chip, charts per tab when given). Its tabs'
  lists are long: `tall: true`.
- The balance form has two text fields (balance, other savings; three
  with a one-off's note): `find.byType(TextFormField).first` / `.at(1)`.
- Projects' tests open it with `home: ['projects']` and a `location`,
  seeded by `seedProjects()` (`test/support/projects_seed.dart`, in a new
  database: Acme is company 1, Nordic AB 2; Website, App, Support and
  Shop are projects 1–4), with `fx` answering 11 kr a euro. A company's
  tabs are found inside the `TabBar` (`tab('Hours')`): "Hours" and
  "Payments" can be texts on the page too.
- The project form's text fields are Name and the rate (or price); the
  hours form's are Hours and What you worked on; the payment form has
  one, the amount, and its projects are `ListTile`s: `choice('App')`,
  `choiceText(tester, 'App')`, `placeOf` (its number) and `isTicked` in
  `test/projects/projects_ui_test.dart`, as is `projectMenu('App')`, the ⋮
  of its row, and `pickCurrency(tester, 'SEK')`, on the chip of any of its
  pages (the seed picks EUR).
- `seedProjects(archived: {1: '2026-11-20'})` archives Website, the one
  that's paid in full; payment 2 is shared by it and App, so it locks that
  one too. A lock is found by its type, `RowLock`.
- Rent's tests open it with `home: ['rent']` and a `location`, seeded by
  `seedRent()` (`test/support/rent_seed.dart`, in a new database:
  Apartment is rent 1, Studio 2; Apartment's payments are 1–3, the 800 €
  one is 3), with `ecb()` (`test/rent/rent_ui_test.dart`) answering
  today's rates with 11 kr a euro and a date's with 11.25 (from 27 Nov
  2026). The rent form's text fields are Name and the rent; the change
  and payment forms have one, the amount. Its forms close with a
  `CloseButton`, which `tester.pageBack()` doesn't find: tap
  `find.byType(CloseButton)`. The app bar's ⋮ is "Rent options", the Rent
  tab's first row's "First month options". `pickCurrency(tester, 'EUR')`
  picks on the chip of either of its pages (the seed picks SEK), and
  `ecb(down: () => …)` answers nothing while that's true.
- Cars' tests open it with `home: ['cars']` and a `location`, seeded by
  `seedCars()` (`test/support/cars_seed.dart`, in a new database: the
  Volvo is car 1, its months Mar – Nov 2026 are km 1–9 (October is 8),
  its winter tyres are tyre 1 and summer ones 2, its fittings 1–3; the
  Toyota is car 2, its all-year tyres 3), with `ecb()`
  (`test/cars/cars_ui_test.dart`) answering a date's rates with 11.5 kr a
  euro (from 27 Nov 2026). The car form's text fields are Name, Licence
  plate and Cost; the km form has one; the tyre form's are Name, Dimension
  and Already done, then "Km in … before" when fitted mid-month; the
  fitting form has only that one, when asked. The app bar's ⋮ is "Car
  options", a kind card's "Summer tyre options".

Frankfurter (`services/prices/frankfurter.dart`, checked 2026-12-01):
- `GET https://api.frankfurter.dev/v1/latest?base=EUR` gives the latest
  ECB rates; `GET /v1/<yyyy-MM-dd>?base=EUR` a date's, which are the
  last working day's on or before it: a Saturday gives Friday's, 25 Dec
  gives 24 Dec, a day whose rates aren't out yet (before about 16:00 CET)
  or a future one the latest. Both answer `{"amount", "base", "date",
  "rates"}`, and `date` says which day the rates are from.

Yahoo Finance (`services/prices/yahoo_finance.dart`):
- `GET /v8/finance/chart/{symbol}?period1&period2&interval=1d&events=split`
  gives `meta` (price, `regularMarketTime`, currency, `gmtoffset`,
  `priceHint`, names) and daily bars; `GET /v1/finance/search?q=` gives
  symbols. Both live on `query1.finance.yahoo.com`.
- It answers **429 without a User-Agent**. Dart's default
  (`Dart/… (dart:io)`) works and browsers send theirs; through the proxy the
  browser's is passed on.
- `meta.chartPreviousClose` is the close before the chart's *range*, not the
  previous session; the previous close is taken from the bars (the last one
  before the market time's exchange-local date).
- Bars are stamped at the session start; their exchange-local date comes
  from `timestamp + gmtoffset`. Closes carry float noise
  (123.66999816894531), so prices are rounded to `priceHint` decimals.
- History is split-adjusted (NVIDIA's closes before its 2024-06-10 10:1
  split come back at a tenth), so purchases need the split adjustment.
- London quotes in pence (`GBp`/`GBX`), Johannesburg in cents (`ZAc`), Tel
  Aviv in agorot (`ILA`): converted to GBP / ZAR / ILS (÷ 100).
- Errors: unknown symbols give 404 with `chart.error.description` ("No data
  found, symbol may be delisted"), passed on as `YahooException.message`.

## Product decisions

Agreed with the user on 2026-11-28. These are the spec.

**The app**
- "Just Utilities": many everyday utilities in one Flutter app, on every
  platform. English UI.
- Home: a **launcher grid** (one tile per utility; a utility opens full
  screen, back leads home) with a settings button (concept A of three).
- **Home starts empty** (asked 2026-11-29; concept A, "Plus tile", of
  three): only a dashed **"+ Add"** tile, always the last one, and "Add
  the utilities you use."; the "+" stays even when every utility is on
  home. It opens **"Add utilities"**, a checklist of every utility (icon,
  name, one line: Stocks is "Purchases, prices and profit"): tick any,
  then "Add n" puts them at the end of home and goes back home. A utility
  already on home is greyed, ticked and "On home", and can't be ticked;
  "Every utility is on home." when all are.
- Each tile has a **⋮ menu**: **Move left / Move right** (the user asked
  to reorder from the ⋮; each shows only when there's a tile on that
  side) and **Remove from home**, which asks ("Remove Stocks? This deletes
  1 stock, 18 purchases and 2 charts from this device. It can't be undone;
  export a backup first to keep them.") and then **deletes everything the
  utility keeps on the device** (chosen over keeping it, or no removing).
- **No device has data without its tile**: the first open after this
  update puts on home every utility that already has data (new installs
  start empty), and a backup import puts on home each utility it adds
  something to.
- Theme: **indigo `#4F46E5` with amber `#D97706` accents** (palette 2 of
  three), light and dark; gains green, losses red. **No** wallpaper colors
  (Material You): always the palette.
- App icon: a white **toolbox** with an amber latch and an indigo rising
  chart line on an indigo `#4338CA` rounded tile (concept B of six).
- Data stays on each device (sembast), **the home list included**: one
  record per utility on home with an int `order`. The preferences
  (shared_preferences) hold only what doesn't matter if it's lost (the
  theme) and have **no version** (the user's correction, 2026-11-29: the
  home list was first put in the preferences, which had a version).
- **Models and migrations** (the user's rules, 2026-11-29): everything
  saved to or read from JSON or the database (records, backup files, the
  web APIs' answers) goes through a **model** (`fromJson` / `toJson`);
  repositories and services only carry JSON between the store or the
  network and the models. A utility's place on home is the **`order` of
  the `Utility` model** (no separate model). Every change of a stored
  format is a **migration in a file of its own**, whose comment says
  exactly what it changes, in **one folder, `lib/src/services/migrations/`,
  used by both the database and backups** (the user, 2026-11-30:
  "Backups and database should have the exact same schema and
  migrations", and one migration service for both instead of two similar
  folders).
- **Folder layout** (the user's, 2026-11-29; see Architecture): by kind
  first. `models/` holds every model, `repositories/` every repository,
  `providers/` every Riverpod provider, notifier and action class (the
  user's name for it), **each in a folder per utility** (the user,
  2026-11-30: "Models providers and repositories should be in folders
  with the name of the utility they are used in. If they are used
  everywhere then in a shared folder"; until then every folder was flat):
  `stocks/`, `finances/`, `projects/`, and `shared/` for what more than
  one utility or the app itself uses. `ui/` the screens
  (`ui/screens/`) and widgets (`ui/widgets/shared/` for widgets of more
  than one screen, `ui/widgets/<screen>/` for one screen's), and
  `services/` one subfolder each for the database, the backup, the
  migrations (since 2026-11-30), the routing and the price APIs
  (`prices/`), and small helpers go in
  `utils/` (the user's name for it). **Only `services/database/`
  changes when the database changes**: it defines the interface
  (`AppDatabase`) that repositories use, and only it knows sembast.

**Stocks utility** (the first utility; the user's Excel sheet `Stocks.xlsx`
with 18 monthly VUAA purchases from 2025-06-30 was the model)
- A purchase is typed in as **date, amount and shares** (as the broker shows
  them); the price per share is calculated as amount ÷ shares. (First agreed
  as date, amount, price; changed when it turned out the sheet's shares come
  from unrounded broker prices: e.g. 530.92 ÷ 126.42 = 4.19965195, the
  sheet has 4.19981805.)
- Only **purchases** are recorded: no sales, dividends or fees.
- Each stock keeps **its own trading currency**; the overall converts to
  **€** with the ECB's daily rates (Frankfurter API), **today's rate for
  everything** (invested and value), so currency moves don't show in the
  overall profit.
- **Stock splits are adjusted automatically** from Yahoo's split data: the
  shares of purchases made before a split are multiplied by its ratio.
- Prices come from **Yahoo Finance** (unofficial, no key; VUAA is
  `VUAA.DE` on Xetra and `VUAA.MI` on Milan, both in €).
- Prices are fetched **once at each app start**, plus a **refresh button**
  (and pull-down on phones). Not on resume.
- Web: browsers block Yahoo (no CORS headers), so the web app calls it
  through **a proxy on the server that hosts the web app** (nginx forwards
  `/yahoo/` to Yahoo, same origin); README documents the rule.
- "How each stock is doing" and "overall": value, invested, profit (€ and %
  = (value − invested) ÷ invested, the sheet's *Total Profit*), shares,
  current price, **change today**, and each purchase's profit %
  ((current price − buy price) ÷ buy price, the sheet's *Profit*).
- **Yearly earnings**: once a calendar year is over, the app saves how much
  was earned in it, per stock and overall: value on 31 Dec − value on 1 Jan
  − money added during the year, with the year's last closing price. Past
  years (2025) are filled in from Yahoo's price history.
  - A purchase added, edited or deleted later in a saved year **recalculates**
    that year and the years after it (they start from its end value); the
    saved year-end prices stay, so only purchase changes move a year.
  - Each stock's figure is in its own currency; the overall converts a
    non-€ stock's year at **today's rate**, like the overall itself, so the
    years add up to the overall profit (and move a little with the rate).
  - Under the amount, smaller and grey, stands **what the user's own money
    earned** (asked 2026-12-27: "is there a better way to see the actual
    winnings over a year in a value and a percentage?"): earned ÷ **the
    money invested on average** that year. The average counts what the
    shares were worth on 1 January all year and each purchase from its own
    day on; the first year starts at the first buy, and nothing is scaled
    up to a full year. VUAA 2025: +7.73% of €1,067.34; 2026 to 28 Nov at
    €128.98: +13.19% of €5,155.00.
  - It replaced **the investment's own return** (chosen 2026-11-29:
    time-weighted, as funds report a year; for one stock its price change
    from the year's start, or its first buy in the year, to its end: VUAA
    +11.41%, +14.35%), which says how the stock did, not the money in it,
    and can be positive in a year that lost money. Not chosen then: "% of
    the money in it" (earned ÷ (value on 1 Jan + money added): +3.3%,
    +8.2%).
  - **Tapping a year opens how it comes about** (concept C of three, then
    confirmed with a confirmation mockup unchanged; not chosen: A, only
    the new percentage; B, both percentages in every row): "Worth on 1
    Jan" (the first year: "First buy" and its day), "Money added", "Worth
    now" (a finished year: "Worth on 31 Dec"), "Invested on average", and
    the investment's own return as before, "VUAA itself +14.35%" ("Your
    stocks themselves" on the overview with several stocks). Years start
    closed, and several can be open at once.
- **Profit % over time** also says what the chosen period earned (asked
  2026-11-29): a line above the chart, "This year +€679.94 · +13.19%"
  (the label grey, the figures green or red; variant 2 of two): the value
  now − the value at the period's start − the money added in it, and
  (since 2026-12-27, as in the yearly earnings; it was the investment's
  own return) its % of the money invested on average in it, so YTD equals
  "2026 so far". **All** is the whole profit and its % of everything put
  in, "Since your first buy +€762.49 · +9.31%", as the overall card and
  the chart's "Now" say: the same amount has one percentage (not chosen:
  +20.95%, by the years' rule). Not chosen in November: only the %, or
  the line's change in points (it drops when you buy, even in a period
  that earned money).
- **Projections** the user adds: a name, **one stock or overall**, a
  **target date**, a growth method, and optional **monthly contributions**
  until the target date. They start from **today's value** (the sheet
  started from the amount invested; the user chose today's value). Methods,
  from the sheet:
  1. your return over the average holding time: today's value ×
     (1 + total return)^(days to target ÷ average holding days), where the
     average holding time is today − the amount-weighted average purchase
     date;
  2. your total return used as a yearly rate: × (1 + total return)^(years to
     target);
  3. a **fixed yearly rate the user types in** (any %): × (1 + rate)^(years
     to target).

  Monthly contributions count **from next month**: one a month until the
  target date (Dec 2026 to Aug 2040 for 1 Sep 2040 is 165), each growing at
  the projection's rate from its month to the target.
- **Charts**: on the overview and on each stock the user adds, removes and
  reorders charts picked from a list — value vs invested over time, profit %
  over time, price with your buys, profit per buy (as in the sheet: each
  purchase's profit % and the total), yearly earnings, projections,
  allocation — each with its own period. **No defaults** (changed
  2026-11-29; at first the overview had value vs invested and yearly
  earnings, each stock profit per buy): a screen has no charts and no
  projections until the user adds them. Until then **"Add chart" stands
  where its charts go and "Add projection" where its projections go**,
  side by side when both are missing (concept B of three); a section
  appears with its first item.
- **Charts are arranged with Edit** (concept B of three): Edit turns a
  screen's charts into a list to drag, remove from (✕) and add to ("Add
  chart" lists the kinds not there yet: each kind once per screen), until
  Done.
- **Projections show where they belong**: the overall's on the overview, a
  stock's on that stock's page. Each row has a ⋮ with Edit and Delete;
  deleting asks first.
- Data entry: the user **types the purchases in** (no Excel import).
- **Backup export/import** (a JSON file) to move data between devices or
  after a reinstall.
- **Adding a stock** (concept B of three): search Yahoo by name or ticker;
  every result loads its price and currency, and **one tap adds it** and
  opens it. Only **stocks, ETFs and funds** are offered (Yahoo kinds
  `EQUITY`, `ETF`, `MUTUALFUND`; no indices, crypto, futures, currencies).
  A stock already added shows "Added" and opens on tap.
- **Editing and deleting a purchase**: a **⋮ menu on each row** with Edit
  (opens the form) and Delete (concept C of three); deleting a purchase
  or a stock asks first (confirmed in the step 3 mockup).
- **Numbers follow the device's region** (8.955,06 € in Greece, €8,955.06
  in the US); dates stay English (25 Nov 2026); times follow the device's
  12/24-hour setting.
- The step 3 screens (mockup, 2026-11-28): overview with "Prices updated
  …", the overall card and the stock cards (charts and projections come in
  step 4); the empty state "Add your first stock"; a red banner when an
  update fails, the last prices staying; the add-stock search with prices;
  the stock page with ⋮ Delete stock; the purchase form; the two delete
  confirmations.
- The confirmed screens (mockup, 2026-11-28): overview (overall card, stock
  list, charts, projections, "Add chart" / "Add projection"), stock detail
  (price and change today, value / profit / invested / shares, charts,
  purchases with their profit %, "Add purchase"), add purchase (date,
  amount, shares; shows the calculated price — the mockup had price and
  calculated shares, before the change above), add projection (name, for,
  target date, growth method with a typed rate for the fixed one, monthly
  contribution, live result).
- The step 4 screens (mockup, 2026-11-28): charts with Edit mode and the
  add-chart list, the seven chart kinds, projections on the overview and on
  each stock with ⋮ Edit / Delete.

**Backup** (step 5, agreed 2026-11-28)
- In **Settings, under Backup** (concept A of three): "Export backup",
  which says what it holds ("1 stock, 18 purchases, 3 charts"), and
  "Import backup". The file covers the whole app; a future utility adds its
  part.
- **Export opens the share sheet on every platform** (Drive, mail, Quick
  Share, Files, …). Linux, whose share sheet can't take files, gets a Save
  dialog; a browser that can't share files downloads it. The file is
  `just_utilities_backup_<yyyy-MM-dd>.json`.
- **Every purchase, chart and projection has a uuid.** An import **adds
  everything whose uuid this device doesn't have, and never removes or
  changes anything here**: an item edited here keeps its edit, and an item
  deleted here comes back if the backup still has it. Stocks have no uuid:
  they're matched by symbol, and a stock this device lacks is added.
- A chart is left out when its screen already shows that kind (**one of
  each kind**, as agreed in step 4); a stock the import adds gets the
  backup's charts for it.
- Before adding anything, the import **explains what will happen**: what
  it adds, what's already here, what's left out, and "Nothing on this
  device is removed or changed" (step 5 mockup). Then "Imported …", and
  prices are fetched for what was added. "Nothing to import" when there's
  nothing new; "Can't import this file" for a file that isn't a backup (or
  is damaged), comes from a newer version, or is from before version 3.
- **The same format as the database** (asked 2026-11-30, after the user
  asked why backups had no version 2 for the home list): a backup file
  holds the database's own stores, record for record (keys and values
  exactly as the database keeps them), with **one version shared with the
  database** and **the same migrations**, which run on a backup's stores
  as on the database. The user's answers: a backup carries **the user's
  data only, as before** (Stocks' stocks, purchases, charts, projections;
  Finances' balances, salaries, charts, currency of the totals; not the
  fetched prices and ECB rates, nor the home list; since then Projects',
  Rent's and Cars' parts too), and **files from
  before** (versions 1 and 2, laid out per utility, like the Finances
  history file made from the sheets) **are refused**, not converted: "Can't
  import this file", with a new backup to be made from an up-to-date app.
  It folds into step 9 (not committed then), so the separate backup
  version 2 of other savings never shipped.
- **Versions**: the database (sembast stores it) and every backup file
  (`"version": 5`) carry the same int version: now **5** (2 was the home
  list, 2026-11-29: a version 1 database gets on home the utilities that
  have data; 3 other savings on balances, 2026-11-30: older balances get
  0; 4 the projects a payment belongs to, 2026-12-27: older payments go to
  the oldest projects that owe, the oldest payment first; 5 the day a
  project was archived, 2026-12-27: older projects are open). Backups
  start at 3 (`firstBackupVersion`). The preferences have
  **no version** (2026-11-29): nothing important is kept there. When the way
  data is saved changes, the version goes up and one migration from the
  version before is added, in a file of its own (see Models and
  migrations); it brings both an older database and an older backup's
  stores up to date. Every record has had its uuid from the start: that's
  no migration. A field that only takes more values, with nothing stored
  to convert, kept the version too (Cars' km with one decimal,
  2026-12-03, the user's choice over a new version that rewrote nothing).

**Android release builds** (asked 2026-11-28)
- Release APKs are built **split per ABI** and **signed with the debug
  key for now**: fine for installing them yourself, not for Google Play,
  and an APK signed with a real key won't install over them later. Before
  Google Play: a release key (`android/key.properties` and a keystore,
  both git-ignored, the passwords kept by the user) and an app id that
  doesn't start with `com.example` (Play refuses those).

**Finances utility** (the second utility; agreed 2026-11-29, from the
user's sheets `Economics.xlsx`, 82 month-end balances from Jan 2020, and
`Salary.xlsx`, 85 salaries from Oct 2019, all in SEK)
- Named **Finances** (the user's pick): month-end balances (savings) and
  salaries in one utility.
- **Layout B** of three: **Savings and Salary tabs**, each with its own
  card, charts, list and form (a floating "Add balance" / "Add salary"),
  and the totals' currency on a chip in the app bar.
- **One balance and one salary a month.** A balance is what's in the bank
  at the end of the month; a month's savings are its balance minus the
  one before, plus its other savings (below). A salary is net and gross;
  the tax is gross − net.
- **Other savings** (asked 2026-11-30): a balance has an optional second
  money field, "Other savings": money saved elsewhere (a fund, a
  pension), which **counts in the savings everywhere but not in the
  balance**, so a month's savings aren't always the difference of two
  balances. The user's answers, one question at a time: it's in **the
  balance's currency** (the form's one SEK | EUR switch covers both; not
  its own switch), it's **0 or more** (a month when money comes back from
  there can be marked a one-off; no minus), and in a **one-off month the
  whole month stays out**, other savings included (not: the other savings
  still count). The look is **concept B** of three: a balance's row says
  "3 000 kr elsewhere" under its month and the card "+8 500 kr in Nov ·
  3 000 kr elsewhere" (the part elsewhere grey); charts stay as they were
  (not chosen: A, only the form shows them; C, savings-per-month bars
  split into "In the bank" and "Elsewhere"). Confirmed with the
  confirmation mockup (2026-11-30): the field under the balance with
  "Optional: saved elsewhere, like a fund; not in the balance", a
  "+8 500 kr saved since Oct 2026" line under it, a one-off month's
  wording ("…saved since Jul 2026, left out of savings"), the delete
  dialog naming it ("November 2026 · 454 500 kr · 3 000 kr elsewhere"),
  and these rules shown with it: the first balance has no savings figure,
  so its other savings don't count either; after months without a
  balance, the other savings are added to the change that covers them;
  stored on the balance, with version 3 of the format (one migration,
  for the database and backups, gives older balances 0; at first this was
  the database at 3 and backups at 2, until the shared format above).
- **Currencies** (the user: every time something is added, its currency
  is selected too; only EUR and SEK for now): every amount is **SEK or
  EUR**, picked in its form every time (SEK | EUR, the last one used
  selected). Totals, changes, averages and charts are in **one currency
  picked on the chip** ("SEK ▾", "Show totals in"); amounts in the other
  currency are converted at **today's ECB rate**, like the Stocks
  overall. Every amount keeps the currency it was typed in (the forms
  show it so), and **the lists show it in the chip's currency** (the
  user, 2026-11-30: "In savings and salary in the lists the values should
  change to the currency that is selected at the top"; at first the lists
  showed each amount as typed).
- **One-off months**: a balance can be marked a one-off with an optional
  note ("Bought the flat"). It's **left out of the savings figures**
  (savings per month and per year, the averages, the share of net pay),
  its other savings too; the balance line keeps it. One-off rows are
  tagged "one-off", tinted, and show their note. (The sheet left its
  one-offs out of its chart only.)
- **A salary counts in the next month's savings** (the user, 2026-12-28:
  "each month's salary is paid at the end of the month. That means it count
  in the next month's savings. E.g. to calculate the amount of salary saved
  in july's savings we calculate from june's salary."): wherever the share
  of net pay shows (the card, savings per year, share of net pay saved), a
  month's savings are divided by the net pay of the month before. At first
  they were divided by the same month's. What a month or a year saved and
  the whole Salary tab didn't change: there a salary belongs to its own
  month.
- **Charts like in Stocks**: a tab has none at first ("Add chart" stands
  where they go), "Add chart" picks a kind, Edit removes and reorders, and
  each chart has its own period (1M … All). Savings: balance over time,
  savings per month (bars), savings per year (each year with a month's
  average and the share of net pay), share of net pay saved. Salary:
  salary over time (net and gross), tax % over time, salary per year.
- **Savings card**: the balance at the end of the latest month and what
  that month saved (with how much of it elsewhere); this year's savings, a
  month on average and the share
  of net pay; a month on average since the first balance, one-offs left
  out. **Salary card**: the latest month's net, gross, tax and tax %; this
  year's net, gross and tax %; everything since the first salary (net, tax
  %). A total's tax % is its tax ÷ its gross (the sheet averaged the
  months' percentages).
- **Forms**: a balance has Month, Currency, "Balance at the end of the
  month", the change since the balance before as you type, "Other
  savings" (optional) and what the month saved with them as you type, the
  one-off switch and its note; a salary has Month, Currency, Net, Gross and
  "Tax … · …% of gross" as you type. Each row has a ⋮ with Edit and
  Delete; deleting asks first.
- **The user's history**: a backup file made from both sheets (every
  balance and salary in SEK, the one-offs Jun 2021, Oct 2021 and Sep 2023
  marked, SEK on the chip, no charts), kept next to the sheets in
  Downloads (`just_utilities_finances_import.json`, **not in the
  project**) and imported once per device with Settings → Import backup.
  It's a version 1 file, so since backups got the database's format
  (2026-11-30) it can't be imported any more (the user's choice): a
  device that has the history exports a new backup instead. (It wasn't in
  Downloads on 2026-11-30.) The user's Finances figures stay out of the
  repository: tests use made-up ones.
- Problems found in the sheets (told to the user): Economics' 2025
  average covers Jan 2025 – Feb 2026 and its 2026 one Mar – Oct, and its
  first month counts as a change of 0; Salary's tax % average leaves out
  Jun – Oct 2026 and averages the months' percentages.

**Projects utility** (the third utility; agreed 2026-11-30, from the
user's sheets `Projects Price.xlsx`, a sheet per project with each day's
date, hours, task and cost = hours × the project's rate, and `Projects
Payments.xlsx`, each project's price, paid and remaining; all in €)
- Named **Projects** (the user's pick of Projects, Freelance, Clients and
  Timesheet); its tile says "Hours, rates and payments". It keeps the work
  the user does for other companies: **companies**, their **projects**,
  the **hours** logged on each (date, hours, what was worked on) and the
  **payments** each company makes.
- **A company has one currency**, EUR or SEK, picked on the company: its
  projects' rates and prices and its payments are all in it (chosen over
  "each payment in EUR or SEK, filling the company's projects in that
  currency" and "every project, converted at today's rate"). Changing it
  relabels the amounts; nothing is converted.
- **A project is billed by the hour or at a fixed price** (asked because
  Green Sites, 5,000 € in the payments sheet, has no hours sheet; not
  chosen: hourly only, or fixed-amount lines next to the hours). An hourly
  project's price is its hours × its rate; a fixed-price project's price
  is typed, and its hours are still logged (what was worked on) without
  changing it.
- **One rate per project**: changing it re-prices all its hours, like the
  sheet's Cost = Hours × the one rate (not chosen: logged hours keep the
  rate they were logged at).
- **A project has a typed start date** (today at first; not chosen: the
  date of its first hours).
- **Every payment belongs to projects of its company** (asked 2026-12-27:
  "Each payment must belong to a project. In the 4th migration add with
  the oldest order projects to the payments. Any new payment still has the
  project selection optional, but it says which project it will be
  connected to if they do not select."). It replaced two earlier rules:
  first (2026-11-30) a company's payments were added up and filled its
  projects in start order, worked out anew each time, so hours logged on an
  older project pulled money back from newer ones (as the payments sheet
  does: 11,000 € paid Green Sites, then 6,000 € of Lead Your Way); then
  (earlier on 2026-12-27: "If it covers more than the rest amount of the
  project then I should add a second etc.") a payment could be for projects
  ticked in its form, and money without one still filled the oldest. Now:
  - **by itself a payment goes to the oldest projects that still owe** (by
    start date; on the same date, the one added first), each up to what it
    owes. The ones ticked come first, in the order ticked, and what's over
    goes to the oldest. A fixed-price project owes its whole price from its
    start date;
  - **the split stays as saved**: hours logged later don't move it; it's
    worked out again only when the payment's amount or projects are edited
    (not chosen: a split that moves with the projects' prices; typing each
    project's amount);
  - **money beyond everything owed stays on the last project the payment
    reaches**, "€250 paid ahead": its next hours use it up, and editing the
    payment moves it. So does what a project was paid too much when its
    hours are deleted or its rate goes down (not chosen: it moves by itself
    to who owes next; it isn't allowed);
  - **a payment needs an open project**; payments saved in a company that
    had no project wait for the first one it gets;
  - **the form** is concept B of three, "inside the list" (not chosen: A,
    lines below the list; C, the result first with "Choose"), built on the
    first round's "tick in a list" (not chosen then: A, though recommended,
    one project field after another; C, chips). Above the list: "Goes to
    the oldest first. Tap to choose yourself.", or "Step Up first, the rest
    to the oldest." The list has the open projects that still owe, in start
    order, each with "€1,000 left"; the ones the payment reaches show their
    place in its order, **outlined when it goes to them by itself, filled
    when ticked**, and what they get ("€2,950 · now paid in full", "€1,050
    · €2,500 left", "€500 · €250 paid ahead"). Once the ticked ones use the
    payment up, the others are greyed and can't be ticked;
  - the Payments tab names each payment's projects under its date ("Step Up
    €2,950 · General Improvements €1,050", "Lead Your Way" when one gets it
    all);
  - **deleting a project deletes what was paid for it** (not chosen: it
    goes to the oldest, though recommended; the project can't be deleted):
    the payments that are all for it, and its part of a shared one, which
    gets smaller. The question says so: "This deletes its 12 lines of hours
    and 1 payment, €6,000. It can't be undone.", "This deletes its 9 lines
    of hours and its €1,050 of the payment of 27 Dec 2026, which becomes
    €2,950. It can't be undone.";
  - **moving a project to another company takes its payments along** (not
    chosen: it can't move while it has some, though recommended; they're
    deleted); a shared payment is split between the two companies. Edit
    project says so under the company: "Its 12 lines of hours and the
    €6,000 paid for it move with it. The amounts become kr; nothing is
    converted."
- **A project can be archived** (asked 2026-12-27: "In that case, the
  project still shows in the charts and the sums. It has to be fully paid.
  It shows under a different list in the company's projects. When a project
  is archived its payments and logged hours can no longer be changed and no
  more hours can be added. Lets keep the date it was archived."):
  - its ⋮ is Edit, Archive, Delete; Archive is greyed, with "Once it's paid
    in full", until then. The date kept is the day Archive is tapped;
  - it asks: "Archive Step Up?" "It stays in the charts and totals. While
    it's archived, its hours and payments can't be changed and no hours can
    be added.", and when it shares one, "That includes the €4,000 payment
    it shares with General Improvements.";
  - locked are its hours, **every payment it's part of (a shared one as a
    whole)**, and the project itself (edit, delete, move): a lock stands
    where their ⋮ was. Its charts can still be arranged. Deleting or moving
    an open project that shares a payment with an archived one takes only
    its own part of it;
  - **Unarchive**, the only item of its ⋮, opens it again without asking;
    archiving again saves the new date (not chosen: archiving is final);
  - the company's Projects tab has a **switch, "Open · 4 | Archived · 1"**,
    above the list (concept C of three; not chosen: A, though recommended,
    a list of its own at the end; B, a folded row). An archived row says
    "€2,950 · archived 27 Dec 2026"; the project's page "Archived 27 Dec
    2026", without Log hours; the overview's card counts them on its grey
    line ("2 archived");
  - backups carry the date; an import adds no hours or payments to a
    project archived on this device, and says so.

  Both confirmed with one confirmation mockup of nine panels, unchanged.
- **Everything Projects shows is in the currency picked on the chip** in
  the app bar ("EUR ▾"), the other converted at today's ECB rate (asked
  2026-12-27: "When I change currency not everything changes to the
  selected one."; option A of three). At first (2026-11-30) only the
  overview's totals and charts were in it (not chosen then: a total per
  currency), and each company and project stayed in its own. Now:
  - the overview's company cards, a company's page (what it owes, its
    projects, hours, payments and charts) and a project's page are in it
    too, and so are the questions asked there before deleting or archiving;
  - **the chip is on a company's and a project's page as well**; picking
    one changes it on all of them (not chosen: B, the chip on the overview
    only; C, only the overview follows);
  - **the forms stay in the company's currency**, as that's what's typed
    and saved.
- **Charts like in Stocks and Finances**: none at first, "Add chart" picks
  a kind, Edit removes and reorders, each chart has its own period. Kinds:
  Earned and paid (over time; the gap is what's owed), Hours per month,
  Earned per month (what each month's hours are worth; a fixed price
  counts in its start month), Paid per month, Per year (hours, earned and
  paid each year), Hours by project. On the overview, on a company's
  Projects tab and on a project's page (which has no Paid per month or
  Hours by project).
- **Layout A** of three ("Companies"; not chosen: B, tabs for projects,
  hours and payments on the main screen; C, hours first), with the user's
  changes to the confirmation mockup (2026-11-30):
  - **Overview**: a totals card (still owed; earned and paid; this
    month's hours and money), a card per company (what it owes, a paid
    bar, "11 000 € of 18 750 € paid", its projects that still owe with
    what each has left, and on one grey line the paid-off ones and how many
    are archived, "Paid in full: Green Sites · 1 archived"), "Add company"
    and "Add chart", and a floating "Log hours" (on the open project of the
    last hours logged).
  - **A company's page has three tabs** (the user's change): **Projects**
    (still owed and a paid bar, its open projects in start order with their
    start date, hours, price, a paid bar and what's left or "Paid in
    full", or the archived ones (the switch above), then the charts; button
    "Add project"), **Hours** (every line
    of the company's hours by month, newest first, each month with its
    hours and money; a line shows what was worked on, its date and
    project, its hours and money; button "Log hours") and **Payments**
    (payments by month, each month with its total and each payment with
    its projects; button "Add payment"). The app bar's ⋮ has Edit
    company and Delete company.
  - **A project's page**: its company, rate (or fixed price) and start
    date, its price, a paid bar with its hours, paid and what's left; its
    charts; its hours by month; button "Log hours"; ⋮ Edit project,
    Archive project, Delete project.
  - **Every project, hours and payment row has a ⋮** with Edit and Delete
    (the user asked; a project's on its company's page has Archive too);
    deleting asks first.
  - **Forms**: Log hours (project, date, hours, "What you worked on";
    shows "2,5 h × 50 €/h = 125 €"); a payment (date, amount, and the
    projects it goes to: see above); a project (company, name, start
    date, By the hour | Fixed price, the rate or the price, "In AI4's
    currency, EUR"); a company (name, SEK | EUR).
  - Deleting a project deletes its hours and what was paid for it (see
    above); deleting a company deletes its projects, hours and payments
    ("Delete AI4? This deletes its 5 projects, 91 lines
    of hours and 2 payments from this device. It can't be undone.").
- **The user's history**: a backup file made from both sheets, kept in
  Downloads (**not in the project**) and imported with Settings → Import
  backup: the company AI4 (EUR) with Green Sites (a fixed price of
  5,000 €, from 1 Mar 2025, the user's date), Lead Your Way, Step Up,
  General Improvements (the payments sheet's "General") and Cogni Train
  (50 €/h, each from its first hours' date), every line of hours, and
  AI4's payments: 5,000 € on 20 Oct 2025 and 6,000 € on 20 Aug 2026 (the
  user's dates). The user's figures stay out of the repository: tests
  use made-up ones.
- Problems found in the sheets (told to the user): Green Sites has no
  hours, Cogni Train isn't in the payments sheet, the payments have no
  dates, and neither sheet names the companies.

**Rent utility** (the fourth utility; asked and agreed 2026-12-01)
- The user's request: "one more utility called Rent. Very simple." A
  **rent** has a name, a **first month** and a rent a month in **EUR or
  SEK**; **payments** can be in either currency, and one in the rent's
  other currency is **saved converted into the rent's currency at that
  date's rate** (the ECB's); payments **cover the months oldest first,
  like Projects**; an **optional end**, else a **new month shows on the
  1st**; after two months away, **both months are there on opening**; the
  rent can **change from a month forward**.
- The user's answers, one question at a time: payments in **EUR or SEK**
  (the same SEK | EUR switch; not chosen: any ECB currency); **a totals
  card with a chip** like Projects, other rents at today's ECB rate (not
  chosen, though recommended: no totals); **charts with Add chart** like
  the other utilities (not chosen, though recommended: none), and **all
  four kinds**: Rent and paid (running totals; the gap is what's unpaid),
  Paid per month, Per year (each year's rent and payments), Rent per
  month; the end is a **last month**, charged in full (not chosen: a date
  with the last month charged by days).
- **Layout B** of three ("Tabs"; not chosen: A, one page with the rent,
  charts, months and payments; C, a year grid of month tiles), confirmed
  with the confirmation mockup unchanged (2026-12-01):
  - **Overview**: the totals card (Unpaid; rent and paid so far, and
    what's paid ahead; this month's rent due) in the chip's currency, the
    "Converted at the ECB rate of …" line when needed, a card per rent
    (what's unpaid, a paid bar, "145 471 kr of 155 600 kr paid · until Feb
    2027", its unpaid months newest first with what's left of each, and
    "Paid in full: Sep 2025 – Oct 2026" on one grey line), "Add rent" and
    "Add chart", the charts, and a floating "Add payment".
  - **A rent's page has three tabs**: **Months** (Unpaid, "9 800 kr a
    month · since Sep 2025", a paid bar, the charts, every month newest
    first with its rent or "9 471 kr of 9 800 kr paid" and what's left or
    "Paid"), **Payments** (by month with each month's total; a converted
    payment reads "850 € = 9 471 kr", "27 Oct 2026 · ECB 1 € = 11.142 kr")
    and **Rent** ("Rent per month": from each change on, newest first, and
    the first month's; button **Change rent**). The app bar's ⋮ has Edit
    rent and Delete rent. Months and Payments' button is Add payment.
  - **Forms**: Add payment (rent, date, SEK | EUR, amount, "= 9 807 kr at
    the ECB rate of 30 Nov 2026: 1 € = 11.208 kr", and what it pays oldest
    month first: "November 2026: 329 kr · now paid in full", "December
    2026: 9 478 kr · 322 kr left"); Add rent (name, SEK | EUR, rent per
    month, first month, "Last month (optional)" with "Leave it empty while
    the rent goes on: a new month comes on each 1st.", "Its currency can't
    change once it has payments."); Change rent (from, rent per month,
    "From January 2027 on: 10 100 kr a month instead of 9 800 kr."; a
    month with a change already says so).
  - "Delete Apartment? This deletes its 16 payments and 1 rent change from
    this device. It can't be undone."; the home tile is a **key**,
    "Monthly rent and payments".
- The rules shown with the mockup (confirmed with it): **months are
  worked out from the rent, not stored**, each due from its 1st, so the
  months that came while the app was closed are there at once and a new
  one appears on its 1st even while it's open; payments add up and **fill
  the months oldest first**, each up to its rent, money beyond the months
  due so far is **paid ahead** and pays the next months as they come, and
  a payment can be dated before the first month but not in the future; a
  payment in the other currency is converted at **the ECB rate of its
  date** (on a weekend, a holiday, or before the day's rates are out at
  about 16:00 CET, the last rate before it) and **saved with it**;
  changing its date, currency, amount or rent converts it again;
  **without a connection Save waits** for the rate ("Try again"); a
  change sets the rent **from a month on until the next change, one a
  month**, the first month's rent being the rent's own (Edit rent); **a
  rent's currency can't change once it has payments**; totals at today's
  ECB rate as in Projects; Add payment on the overview starts on **the
  rent of the latest payment, in its currency**; every row has a ⋮ with
  Edit and Delete, deleting asks first, and deleting a rent deletes its
  payments and changes; backups carry Rent; Remove from home deletes it
  all.
- **Everything Rent shows is in the currency picked on the chip**, as in
  Projects (asked 2026-12-27: "Yes, Rent too", to the question whether
  Rent's cards and pages should follow its chip like Projects' now do).
  Until then only the totals and the overview's charts did, each rent
  staying in its own currency. Now:
  - the rent cards, a rent's page (its three tabs and its charts) and the
    questions asked before deleting are in it too, the other currency
    converted at today's ECB rate, and **the chip is on a rent's page as
    well**;
  - **the forms stay in the rent's, or the payment's, currency**;
  - a payment **made in the picked currency** for a rent in the other one
    shows **what was paid** (option A of three): "€850", its month's total
    adding up what the rows show. On the Months tab it still counts as what
    it came to in the rent's currency ("€843 of €872 paid" at today's
    rate). With the rent's own currency picked it reads "€850 =
    kr9,470.70", as before. Not chosen: B, "€850 = kr9,470.70" whichever
    currency is picked; C, "€843" with "paid €850" under it.

**Cars utility** (the fifth utility; asked and agreed 2026-12-02)
- The user's request: a utility called **Cars**: add a car with a
  **name, licence plate, date of purchase and cost**, the cost in **EUR or
  SEK**, saving **the conversion rate of that date**; add **how many
  kilometers were done each month**; **tyres**, one for summer, one for
  winter and one all-year, **all optional**, each with its **dimension,
  name, when it was fitted** and **the km it has done according to what's
  fitted**, optionally **km already done** when added; **charts for
  kilometers and tyres**.
- The user's answers, one question at a time:
  - a month's km are typed as **km driven that month** (not chosen: the
    odometer at the month's end);
  - a swap is a **fitting**: "Fit tyres" puts a set on from a date, the set
    on before comes off then, and each set keeps when it was on, so its km
    add up over every season; a new set's form has "Fitted on" for its
    first time (not chosen: one "fitted on" date per set, changed at each
    swap);
  - when the tyres change in the middle of a month, **the user says how
    many km the first set did that month** (the user's own answer, not
    one of those offered: shared by days, all to the set on longest, all
    to the set on at the month's end): a fitting holds the km the car did
    that month before it, which count for the set that came off, and the
    rest of the month's km go to the set put on;
  - **new tyres of a kind keep the old set as a past set**, with its km
    and dates, which the tyre charts still show; a car has one current set
    of each kind (not chosen: editing the set, its km starting again);
  - **a totals card with a chip**, like Projects and Rent, every car's
    cost converted at **its own purchase date's rate** (so it never moves),
    with the cars' km (not chosen: today's rate, as the other utilities;
    no totals);
  - charts, all kinds offered: **Km per month, Km per year, Total km over
    time** (the overview, for every car, and a car's page), **Km by car**
    (the overview), and on a car's page **Km per tyre set, Tyre km over
    time, Km per month by tyres, Tyres on the car**.
- **Layout B** of three ("Tabs"; not chosen: A, one page with the car, its
  km, a Tyres card, the charts and the months; C, a timeline of months and
  swaps together with one Add menu), confirmed with the confirmation
  mockup unchanged (2026-12-02):
  - **Overview**: the totals card ("Driven in 2026", its km, "November
    1 890 km · 1 729 km a month", "2 cars · bought for 416 350 kr"), a card
    per car (name and plate, "14 700 km in 2026 · 42 530 km since Mar
    2024", the set on it now with its km and "On since 28 Oct"), "Add car",
    "Add chart", the charts, and a floating "Add km".
  - **A car's page has two tabs**: **Kilometers** (the car's plate, purchase
    date, cost "= 25 225 €" and its ECB rate; "Driven in 2026", the latest
    month, a month on average and the km since its first month; the
    charts; its months by year, a month whose tyres changed saying
    "Summer 940 km · winter 450 km"; Add km) and **Tyres** ("On the car
    since 28 Oct" with the set's name, kind, dimension, km and this
    season's; a card per kind (Summer, Winter, All-year) with its set and
    "On since" / "Off since", or "Add tyres"; Past tyres; the charts; the
    Fittings; Fit tyres). The app bar's ⋮ has Edit car and Delete car.
  - **Forms**: Add car (name, licence plate, bought on, SEK | EUR, cost,
    "= 25 225 € at the ECB rate of 15 Mar 2024: 1 € = 11.457 kr"); Add km
    (car, month, km driven, "Summer tyres 940 km before 28 Oct · winter
    tyres 450 km"); Fit tyres (tyres, date, "Km in October before" with
    "What the summer tyres (Michelin Primacy 4) did in October before the
    swap. The rest of October's km go to the winter tyres.", and the
    month's split); Add tyres (Summer | Winter | All-year, name,
    dimension, "Already done (optional)", "Fitted on (optional)", "These
    replace the Michelin Primacy 4 (28 890 km), which move to past
    tyres.").
  - Tyre colors: **summer amber, winter indigo, all-year teal, past sets
    lighter**; the home tile is a **car**, "Kilometers and tyres".
- The rules shown with the mockup (confirmed with it): **one km entry per
  car and month**, whole km (one decimal since 2026-12-03, below), 0 or
  more, from the purchase month to this
  month, a new one on the month after the car's latest, a month without
  one counting nothing; **Fit tyres** puts a current set on from a date,
  not before the purchase, not in the future, **one fitting a day**; in the
  middle of a month (not the 1st, not the purchase day) it **asks the km
  the car did that month before it**, which go to the set coming off, the
  rest of the month to the set put on, and **a month's km can't be less
  than what its fittings say**; **a set's km** are its already-done km
  plus its share of every month it was on, **"this season"** since its
  latest fitting; Edit tyres changes kind, name, dimension and already
  done, fittings are edited in the Fittings list; **the current set of a
  kind is the one fitted first most recently** (one not fitted yet counts
  as newest), the older ones of that kind are **past tyres** and can't be
  fitted, so new tyres move the old ones to past and an older set added
  from history goes straight to past; **the cost keeps the ECB rate of
  its purchase date** (or the working day before), like Rent's payments,
  fetched again when the date or currency changes, Save waiting without a
  connection; **the totals** in the chip's currency, each cost at its
  saved rate, with this year's km, the latest month, a month on average
  (this year's km ÷ its months with km), in the currency of the car
  bought last until the chip is used; **charts** start with none, periods
  on all but Km per year and Km per tyre set; **every month, tyre set and
  fitting has a ⋮** with Edit and Delete, deleting asks; deleting a car
  deletes its km, tyres and fittings ("Delete Volvo V60? This deletes its
  33 months of km, 3 tyre sets and 7 fittings from this device. It can't
  be undone."), deleting a set its fittings (the set on before staying on
  until the next fitting); backups carry Cars; Remove from home deletes it
  all.
- **Km have one decimal** (the user, 2026-12-03: "In the car utility the
  km should be float with one decimal digit"; they were whole): every km
  typed in Cars (a month's km, a set's "Already done", a fitting's "Km in
  … before") takes one decimal at most. The user's answers, one question
  at a time: they're written with their decimal **only when they have
  one** (1,890.4 km, 1,390 km; concept A of two, like amounts with cents
  only when they have any; not chosen: B, always one decimal, 1,390.0 km),
  sums and averages too ("1,336.6 km a month"), chart axes staying whole;
  and the format **stayed at version 3** (not chosen, though recommended:
  a new version with a migration that rewrites nothing, so that an app not
  yet updated would call a backup with a decimal km "from a newer version"
  instead of "damaged"). Whole km saved before are valid as they are.

**Open points**: none.

### Implementation choices (made by Claude)

Named to the user; ask before changing the *behavior* they describe.

- App id `com.example.just_utilities` (like the user's other apps); version
  starts at 0.1.0+1.
- Path URLs on web (`/stocks`, not `/#/stocks`).
- Settings has the theme mode (System / Light / Dark, saved with
  shared_preferences; System by default).
- Cards have a hairline border and no shadow; form fields are outlined.
- `cupertino_icons` was removed (unused).
- The refresh keeps what it fetched (quotes, daily closes, splits, ECB
  rates) in the database, so the last prices show offline.
- History reaches 7 days before a stock's first purchase (7 days back when
  it has none). Later refreshes fetch from 7 days before the last stored
  close and merge; a split not seen before makes it fetch the whole history
  again (Yahoo re-adjusts every earlier close).
- "Change today" is the latest session's change: the price against the
  previous session's close (on a weekend, Friday's change).
- The overall leaves out stocks with shares but no price yet or no € rate
  (`Portfolio.missing`, for the screen to mention); its day change is
  unknown if a counted stock's is.
- The ECB rates are fetched only when some stock isn't in €, all currencies
  in one request.
- London / Johannesburg / Tel Aviv minor units become GBP / ZAR / ILS.
- `--dart-define=YAHOO_URL=…` overrides where Yahoo is reached (default:
  `https://query1.finance.yahoo.com` native, `/yahoo` on web).
- A stock is titled by its ticker (the symbol without its exchange suffix:
  VUAA for VUAA.DE); its card keeps exchange and currency visible and
  shortens a long name. The overview's card shows the current price after
  the ticker (the user asked, 2026-11-30): on the same line and baseline,
  grey, in the stock's currency with two decimals ("VUAA €129.28"); no
  price before the first one is fetched.
- Search waits 400 ms after typing; each result's price is a chart from 7
  days back, and adding a stock keeps that chart, so its price shows at
  once. Yahoo's names have runs of spaces collapsed.
- A purchase date can't be in the future (the date picker stops at today;
  a new purchase starts on today). Typed numbers take a point or a comma
  (with both, the last one is the decimal separator).
- Leaving a changed purchase form asks "Discard changes?".
- Saving a purchase dated before the stored price history starts a refresh,
  which fetches the missing history and any split in it.
- Pull down to refresh on the overview and the stock page; the overview
  also has the refresh button. The overall card lists stocks it can't
  count yet ("Not counted: … (no price yet)").
- On wide screens (desktop, web) the content is at most 720 px wide,
  centered.
- The stock page shows a spinner, not "This stock isn't here", while the
  holdings catch up with a stock just added (`stockExistsProvider` checks
  the database), and keeps its last look while it slides away after the
  stock is deleted.
- A refresh always ends (`finally`), and an unexpected error in one symbol
  (or in Yahoo's answer's shape) is recorded as that symbol's failure
  instead of stopping the others.
- Yearly earnings aren't stored as figures: they're worked out each time
  from the purchases and the stored daily closes (a year ends at its last
  close on or before 31 Dec). That gives the agreed behavior: a purchase
  changed later recalculates its year and the ones after it, and the
  year-end prices stay as stored. The current year shows as "2026 so far",
  at today's price. A stock whose history doesn't reach a year end yet
  (until the refresh fetches it) says "refresh the prices"; the overall
  leaves it out meanwhile.
- Projections: a new one starts with today + 10 years as its target and
  "your return over the average holding time" as its method; the date
  picker starts tomorrow. Growth compounds by days,
  (1 + rate)^(days ÷ 365.25); the holding-time method's yearly rate is
  (1 + total return)^(365.25 ÷ average days held) − 1, which grows exactly
  like the sheet's formula. Contributions are added on the 1st of each
  month from next month while before the target date, in the projection's
  currency (€ for the overall, the stock's own otherwise). The form shows
  each method's current yearly rate ("15.7% a year now") and the result as
  you type. A projection that can't be worked out says why: its date has
  passed, no price yet, needs purchases, needs a day of history, no rate.
- The overview's charts and projections cover the stocks the overall
  counts, in € at today's rates.
- Charts: a period (1M, 3M, 6M, YTD, 1Y or All; All at first) on the four
  over time — value vs invested, profit % over time, price with your buys,
  profit per buy —, picked from a menu on the chart. Price with your buys
  is only on a stock's page, allocation only on the overview. Value over
  time has a point on every trading day plus today (at the current price),
  thinned to at most 300 points, with invested drawn as dashed steps.
  Profit per buy on the overview shows every counted stock's purchases,
  with the overall's profit % as the total. The projections chart draws the
  past year's value, then each projection as a dashed curve to its date.
  Touching or hovering a chart shows that day's values. Series colors:
  indigo, amber, then teal, pink, sky, lime, orange, violet.
- Chart changes (Edit, a period) are saved at once. A stock's chart list
  and projections are deleted with it (same transaction). With no stocks
  the overview shows "Add your first stock"; its charts and projections
  stay stored for when one is added.
- Today's date (`todayProvider`) moves on by itself: it checks the clock
  every minute and when the app comes back to the foreground. Prices are
  still fetched only at start and on demand.
- A projection page under a stock id that isn't a number shows "Page not
  found"; one for a stock or projection that isn't there says so.
- A purchase, chart or projection keeps its int key on the device (pages,
  order); its uuid names it across devices. The uuid is a required
  constructor argument, never a default, so an edit (the forms build a new
  object) can't give an item a new identity; the forms hold it in state.
- Charts already stored on a device (the earlier defaults) stay; Edit
  removes them.
- The home list is the database's `home` store: one record per utility
  on home, keyed by its id, its value `Utility.toJson()` (`{order: n}`, 0
  for the first tile), all rewritten in one transaction on every change.
  `Utility.fromJson(id, json, utilities)` gives the utility of the list
  at its place (the rest of a utility is defined in code); utilities are
  equal when their ids are. A utility has an `id` (also its backup
  section's key) and a one-line `description`, and says what it keeps (the
  remove
  dialog's counts, as in Settings → Backup) and how to delete it.
- A migration works on the raw records of its time, by store and field
  name, never through today's models (they follow the current format; a
  migration must keep doing the same thing for every older database and
  backup), so the migrations are the one place with raw JSON. It reads
  and writes through `DatabaseSession` (the interface repositories use),
  which is the database while it opens (`SembastSession`, in the
  transaction that opens it and saves the new version, so one that fails
  changes nothing; a new database runs none) or a backup's stores held in
  memory (`MemoryStores`: records by key, returned in key order, values
  copied in and out). A store a backup doesn't carry is empty there: v002
  run on a version 1 backup would add a `home` store the import ignores.
- The version is the newest migration's (`schemaVersion`, in
  `services/migrations/migrations.dart`), for the database and backups
  alike; a test checks that the migrations go up one version at a time,
  and each migration's test runs it on a database and on a backup's
  stores and expects the same records. Files are named
  `v<version in 3 digits>_<what>.dart`, so they sort by version.
- `prepare` (which gave uuids to development data at every start),
  `prepareUtilities` and `Utility.hasData` are gone: every record has had
  its uuid from the start (the user, 2026-11-29), and migration 2 counts
  Stocks' stores itself.
- A list kept in one record (a screen's charts, a symbol's splits) is
  read and written by `listFromJson` / `listToJson` on its item's model.
  Yahoo's and Frankfurter's answers are parsed by
  `SymbolMatch.listFromJson` / `fromJson`, `YahooChart.fromJson`,
  `YahooException.ofAnswer` and `FxRates.fromFrankfurter`.
- The keys earlier builds kept in the preferences (`version`, `home`) are
  removed when the app starts.
- Stocks "has data" (for the update) when it has a stock or a projection;
  charts alone don't count, as earlier versions made the overview's by
  themselves. Removing Stocks deletes its stocks, purchases, charts and
  projections, the fetched prices (the ECB rates are shared and stay),
  and the last refresh's failures.
- A utility's pages open only while it's on home: its URLs (a bookmark,
  the browser's history) otherwise lead home.
- The tile's ⋮ shows only the moves possible (with one tile, only Remove
  from home). The Add tile's tooltip is "Add utilities"; "Add n" is a
  floating button shown while something is ticked.
- The money invested on average over some days is the value at their start
  + each purchase × the days from it to their end (its own day included) ÷
  all the days. When nothing was held before them, they start at the first
  purchase (the empty months would shrink the average). It's chosen over
  the exact money-weighted return (an equation to solve) because anyone
  can check it from a year's details, and it's close: +7.73% and +13.19%
  against +7.84% and +13.34% for the sheet's purchases.
- An opened year isn't remembered: they're all closed when the page is
  opened again. The overview names the stock ("VUAA itself") while only
  one stock has purchases.
- The investment's own return (in a year's details) chains the stretches
  between purchases: at each purchase the holdings are valued with the
  bought stock at its buy price and the others at their last close before
  that day (in € at today's rates for the overall). With one stock that's
  exactly its price change; for the overall it's an approximation, as the
  other stocks' prices at the moment of a purchase aren't known.
- A period's start value is at the last close before its first day (as a
  year starts at the previous year's last close). The periods in words:
  Past month, Past 3 months, Past 6 months, This year, Past year, Since
  your first buy.
- The backup file is indented JSON (readable in a text editor):
  `stores`, each store's name with its records as `{"key": …, "value":
  {…}}`, written from the models (`toJson`, keyed by their ids), so they're
  the database's records exactly (a test compares an export with the
  database's raw records). Every backed-up store is written, empty ones
  too. The ids are the exporting device's: an import maps a record's
  stock id to the file's stock and so to its symbol, and new records get
  this device's own keys. Only what reads back is exported (purchases and
  charts of stocks that are there). Prices aren't in it: an import starts
  a refresh when it adds stocks or purchases.
- Reading a backup is strict: anything the database wouldn't keep (a
  record whose stock id isn't one of the file's stocks, a charts record
  of no screen or of another tab's kinds, a key of the wrong type, an
  amount that isn't positive, an unknown chart kind or growth method)
  makes the file "damaged" and nothing is imported. A uuid or symbol that
  comes twice is taken once; a missing store is empty; stores no utility
  reads are ignored. An older file is migrated in memory first, and one
  that a migration can't handle is "damaged" too.
- A stock the import adds gets exactly the backup's charts for it (maybe
  none); a stock already here keeps its charts and gets only kinds it
  lacks, at the end. A chart already here by uuid counts as "already here";
  one of a kind its screen shows is "left out".
- The dialog's plan is made when the file is read; the import itself runs
  in one transaction that checks uuids, symbols and kinds again, so a
  second import of the same file adds nothing.
- On phones the import's picker shows every file (they filter by MIME
  type, which a shared file may lack); computers and the web filter
  `*.json`.
- The backup card shows a progress bar while it works, not while a dialog
  waits for an answer. Export's subtitle counts what the file holds:
  stocks, purchases, projections, charts.
- macOS: the entitlements gained `network.client` (missing since step 2,
  so a macOS build couldn't reach Yahoo) and
  `files.user-selected.read-only` (the import). Android: the main
  manifest gained the INTERNET permission (only the debug and profile
  manifests had it, so a release build couldn't reach Yahoo).
- The import dialog names up to three new stocks, projections and charts
  ("2 charts: Allocation on the overview, Profit per buy on VUAA's page")
  and up to three left-out charts; more are only counted.
- Export keeps the card busy while the share sheet is open, so a second
  tap can't share twice.
- A chart with nothing to draw says "No prices yet." when its screen has
  purchases (before the first refresh, or offline after an import) and
  "Add purchases to see this chart." only when it has none; profit per buy
  says "No purchases in this period." for a period without any. A stock
  without a price draws no value line (not one at 0).
- Finances' tile is a piggy bank (`Icons.savings_outlined`), "Savings and
  salary, month by month".
- Until the chip is used, Finances' totals are in the latest balance's
  currency (else the latest salary's, else EUR). The pick is kept in the
  database (`financesSettings`), as a backup carries it, not in the
  preferences.
- A month's change is its balance minus the previous one, both in the
  totals' currency, and what it saved (`SavingsMonth.saved`) is that
  change plus its other savings (converted like the balance). After months
  without a balance the change covers all of them (March → May is two
  months), the other savings typed with it are added to it, and averages
  divide by the months covered. The first balance has no change, so
  nothing saved (its other savings don't count).
- The share of net pay takes each month that counts with the salary its
  savings were made from, the month before's (`SavingsMonth.payMonths`): a
  one-off's savings are left out with that salary, a month without one
  isn't in the share (its own salary doesn't stand in), and a change after
  a gap counts only when every month it covers has one before it (April –
  May's needs March's and April's). A year adds up its months so, its
  January with the December before, and a chart's period looks back a month
  for its first one. So a year with a one-off shows a higher share than the
  confirmation mockup did, which divided by the whole year's pay. The
  chart says "Saved ÷ the previous month's net pay, one-offs left out",
  and "No month in this period has savings and the previous month's
  salary." when that's so; the card and the yearly rows still say just "of
  net pay".
- A chart's legend wraps when it's wider than the chart (on a phone).
- A change belongs to its month's year (January's is January −
  December). The cards' "This year" is the latest entry's year ("In 2025"
  once that isn't the current one); the yearly charts call the current
  year "so far", with an outlined bar, and leave out years where nothing
  counts.
- Finances writes amounts in whole kronor or euros in the region's format
  (`Formats.wholeMoney` / `signedWholeMoney`) and percentages with one
  decimal (`shortPercent`); the forms keep what was typed exactly.
- A new balance or salary is for the month after the latest one (this
  month at most), in that one's currency (else the totals'). The month
  picker (a year with arrows and its twelve months) stops at this month.
  A balance is 0 or more; a salary's net is above 0 and not above its
  gross ("Gross can't be less than net"). A month that has a balance (or
  salary) already says so under the field ("October 2026 has a balance
  already; edit that one instead.") and Save waits. Leaving a changed
  form asks "Discard changes?".
- The one-off note shows, and is kept, only while the switch is on.
- A balance row shows the amount and what the month saved in the totals'
  currency (the latter grey for a one-off, which doesn't count), and under
  the month a one-off's note and its other savings ("kr3,000 elsewhere"),
  joined by " · "; a salary row shows net, gross and tax %. All in the
  totals' currency, at today's rate (from `FinancesFigures.savings` /
  `pay`); while a needed rate is missing, a row shows its amounts as typed
  and no month's savings. A delete's question names the amounts as the row
  shows them; the forms show them as typed.
- Other savings in the form: an empty field is 0 (an edited balance with
  0 shows it empty); what isn't a number says "Enter a number, like
  3000"; a minus can't be typed. The balance field's keyboard action is
  Next (to Other savings), Other savings' is Done (saves). The change
  line under the balance stays; with other savings typed, a line under
  them says what the month saved, and it, not the change line, says
  ", left out of savings" for a one-off. `Balance.otherSavings` defaults
  to 0, like `oneOff` and `note`. The delete dialog adds "· kr3,000
  elsewhere", and the chart list now describes Savings per month as "What
  each month saved, one-offs left out" (was "added").
- Finances' charts put each month on its first day; `DateLineChart(
  monthly: true)` names months on the axis and when touched. Savings per
  month and share of net pay are bars (`MonthBarChart`: amber up, red
  down, the first, middle and last months named, inside the chart). A
  month is in a period when any of its days is, and All reads "Since Jan
  2020". Above the chart, savings per month says what the period saved
  and a month on average, share of net pay the period's share, tax % over
  time the period's tax %. Salary per year shows a year's month count only
  when it isn't 12.
- The ECB rates are shared (`ExchangeRates`, `fxRatesProvider`): Stocks'
  refresh saves them when a stock isn't in €, and `EcbRates`
  (`ecbRatesProvider`, started with the app; it was Finances' own
  `FinancesRates` until Projects came) fetches them once a run, as soon as
  Finances, Projects or Rent needs them (`ratesNeededProvider`: an amount,
  a company or a rent not in the currency on its utility's chip), with "Try
  again" after a failure. While a needed rate is missing the cards wait and the charts
  say so; with one, a line (`RatesNote`, shared) says "Converted at the
  ECB rate of 27 Nov 2026: 1 € = 11.208 kr." Removing a utility keeps the
  rates.
- The utilities share the chart editor (`ChartsEditor<C, K>`,
  `pickChart`), `ChartPeriod` (a file of its own), the yearly bars
  (`YearBar`, in rows: `YearRow`, which was `FinanceYearRow`), the month
  bars (`MonthBarChart`), the line above a chart (`PeriodLine`) and the
  currency chip (`CurrencyChip`, given the currency, what picking one does
  and what it's the currency of); Finances' and Projects' forms share
  `CurrencySwitch`.
- No version went up when Finances came (step 8): its stores were new
  (the database stayed at 2). Other savings changed the format of
  balances: version 3, whose migration merges `otherSavings: 0` into every
  `balances` record. Reading backups strictly is shared
  (`models/shared/backup_json.dart`, with `intKeyOf` for int-keyed stores); a
  balance without `otherSavings` is "damaged".
- A backup older than `firstBackupVersion` (3) says "It's from an older
  version of Just Utilities (backup version 1), which this version can't
  import. Make a new backup with an up-to-date Just Utilities and import
  that." (the newer-version message is as before).
- Finances' import dialog names the months it adds ("82 balances, Jan 2020
  – Oct 2026"), up to three charts ("1 chart: Savings per month on
  Savings"), and a balance or salary left out because this device has
  another for its month ("Oct 2026's balance, as this device has another
  for that month."); more than three are only counted.
- Finances opens on its Salary tab under a salary's form
  (`/finances/salaries/…`), so closing the form leads back there.
- Projects' tile is a briefcase (`Icons.work_outline`), "Hours, rates and
  payments". A company's currency is a `FinanceCurrency` (EUR or SEK,
  `CurrencySwitch`); a new company starts in the chip's currency, and
  editing its currency says "Changing it relabels AI4's rates, prices and
  payments; nothing is converted." Company names needn't be unique.
- Until the chip is used, Projects is shown in the currency of the
  company with the latest hours (else the first company's, else EUR),
  `projectsCurrencyProvider`; the pick is kept in the database
  (`projectsSettings`), as a backup carries it. Its menu says "Show
  amounts in", as Rent's does (Finances' and Cars' say "Show totals in").
- Projects and Rent write a company's or a rent's money through
  `ShownMoney` (`companyMoneyProvider(company.currency)`,
  `rentMoneyProvider(rent.currency)`): in its own currency with cents only
  when it has any (`Formats.amount`: €7,000, €112.50); converted, in whole
  units (kr78,666), as Finances' lists, but what would round to 0 keeps
  its cents (€0.36), and an hour's price is to the cent (kr561.90/h). The
  totals and the charts are in whole units (`wholeMoney`), hours with up
  to two decimals (`Formats.hours`: 1.5 h).
- While the rate is missing, a company's or a rent's amounts and charts
  stay in its own currency on every page (the overview's totals and charts
  wait), under the reason and "Try again" (`RatesNote`, on each tab with
  amounts and on a project's page; with the rate, "Converted at the ECB
  rate of …").
- A company's, a project's or a rent's name that doesn't fit next to the
  chip takes two smaller lines in the app bar instead of being cut
  (`NameTitle`).
- A line of hours is above 0 and at most 24 hours, and "What you worked
  on" is required. Hours, payments and start dates can't be in the future
  (the pickers stop at today); new ones are dated today.
- Log hours on the overview starts on the open project of the latest hours
  added (on a company's Hours tab, of that company's projects; on a
  project's page, that project). Its dropdown lists every open project
  ("App · Acme" with more than one company), so a line can move to another
  project. The overview shows Log hours while there's an open project; a
  company's Hours tab (and its Payments tab Add payment) while it has one.
- A new company opens its page after Save (its projects come next); the
  other forms close back to where they were opened. Leaving a changed form
  asks "Discard changes?".
- The overview lists companies in the order they were added; a project
  that costs nothing yet says "No hours yet" (and isn't "paid in full").
  "Add company" and, until the overview has a chart, "Add chart" stand
  side by side under the cards.
- A company's page FAB follows its tab: Add project, Log hours, Add
  payment. It opens on Hours under `…/:companyId/hours/…` and on Payments
  under `…/:companyId/payments/…`, so closing a form leads back there. A
  project's page is under its company's (`…/:companyId/projects/:id`), so
  back leads to the company; it finds the project by its own id.
- Deleting from a company's or a project's page leaves for the overview
  or the company's page first, then deletes (like the stock page).
  Deleting a project names its lines of hours and what was paid for it:
  "This deletes its 4 lines of hours and 1 payment, €3,000. It also takes
  its €1,000 out of the payment of 15 Aug 2026, which becomes €500." (of
  several shared ones, "its €300 of 2 payments it shares with other
  projects").
- What a payment's form says is left on a project after it is what the
  company shows once it's saved, with every payment counted
  (`PaymentPlan`; a test compares the two).
- The form lists the open projects that owe something without this payment,
  and the ones it belongs to. When none owes, it lists every open one and
  says "Nothing is owed, so the newest is paid ahead. Tap to choose
  yourself.", or, with one ticked, "Nothing is owed, so App is paid ahead."
  Projects can be ticked before the amount is typed (they then say only
  what's left); a ticked one the payment doesn't reach says "Nothing left
  for it" and isn't saved. The amount's Done (Enter) only closes the
  keyboard, as the list comes next.
- An edited payment opens with its projects ticked. Its split stays as
  saved until its amount changes or a project is ticked or unticked; then
  it's worked out anew, next to the other payments as they are. Typing the
  saved amount again (with nothing ticked) brings the saved split back.
- What's typed as a payment, a project's price and a payment's parts are to
  the cent (`toCents`, `priceOf`: hours can cost €59.375, which is €59.38),
  so rounding leaves nothing over.
- Money of a payment without a project (`Payment.waiting`, "No project
  yet") exists only in a company without an open project: it's connected,
  as a new payment would be, as soon as there's one (`connectWaiting`: a
  project added, moved there or unarchived, or an import).
- "X of Y paid" counts only what's owed (`CompanyStatus.paidOfPrice`), and
  what's ahead is said next to it ("€18,750 of €18,750 paid · €1,250 paid
  ahead"). A project's money ahead pays no other, so a company can owe and
  be ahead at once.
- A project that moves takes its part of a shared payment as a new payment
  (same date, a new uuid); the rest keeps the uuid. A backup made after
  that and imported where the project hasn't moved adds that part once
  more, as an import never changes a payment that's there.
- A payment's row says how much each project gets only when it isn't all
  for one. A no-break space keeps an amount on its project's line when the
  row wraps. Its delete question names them the same way.
- Archiving needs a price that's all paid; being paid ahead is fine. The
  archived list has the last archived first. The switch shows only while
  something is archived (else the list is headed "Projects · 3") and starts
  on Open, which can say "No open projects. Add one, or unarchive one to
  work on it again." The ⋮ on the overview's card has no Archive (only
  projects that still owe are there).
- A lock (`RowLock`) says why when it's tapped (for 4 seconds) or pointed
  at: "Step Up is archived, so its hours can't be changed". The form of
  something locked, opened by its URL, says "Step Up is archived" and leads
  to its page (`ArchivedNotice`). Deleting a company, or changing its
  currency, includes its archived projects.
- Migration 5 also connects payments (migration 4's `connectPayments`
  again), as the first build with version 4 saved some without a project.
  A temporary test on 4,000 random sets of data checked that what's owed
  and what each project has paid are the same before and after.
- Projects' charts: Earned and paid draws running totals as steps (on
  each day something changes, the day before's total and the day's), from
  the period's start (the day before the first event for All); per-month
  bars have every month from the first with something (or the period's
  start) to this month, empty ones at 0, with the period's total and a
  month on average above (Earned and paid: what the period earned and was
  paid); Hours by project (a ring and a list) has a period too; Per year
  shows each year's earnings as a bar with its hours and payments. A fixed
  price counts as earned on its start date (also in the overview's "this
  month"). A project's "paid" over time is its parts of the payments on
  their dates. Archived projects are in every chart.
- No version went up when Projects came: its stores were new (as with
  Finances in step 8).
- Projects' import names up to three new companies, projects and charts
  ("1 company: AI4"; a chart "on the overview" or "on AI4's page"), the
  months of the lines of hours and payments it adds ("91 lines of hours,
  Mar 2025 – Nov 2026"), and up to three charts left out; more are only
  counted. A project, line of hours or payment joins the company or
  project of its uuid, here already or added with it; a chart its screen
  (by its company's or project's uuid) when that screen lacks the kind. A
  payment's part for a project that's another company's here (it was moved)
  goes to that company, as a payment of its own. Left out are hours and
  payments of a project archived here ("2 lines of hours and 1 payment for
  Website, as it's archived on this device."; only counted when they're of
  more than three projects). A project that's new here comes archived if it
  was, with everything it has; one that's here stays as it is. Reading is
  strict: a payment for another company's project, for the same one twice
  or for more than all of it, or without its list of projects, or an
  `archived` that's neither a date nor null, makes the file damaged.
- The user's history file (`just_utilities_projects_import.json`, made
  2026-11-30 from both sheets, version 3) was checked with a temporary
  test against the payments sheet: 275 h, €18,750 earned, €11,000 paid,
  Green Sites paid in full, Lead Your Way €1,000 left, €7,750 owed (Cogni
  Train's €250 included); imported in the browser pane it shows the same.
  Its payments go to Green Sites and Lead Your Way (checked 2026-12-27 with
  a made-up file of the same shape).
- Rent's tile is a key (`Icons.key_outlined`), "Monthly rent and
  payments". No version went up when Rent came: its stores were new (as
  with Finances and Projects).
- A payment in its rent's other currency keeps its `conversion`
  (`RentConversion`): the amount in the rent's currency to the cent, the
  rate (the rent's currency per one of the payment's, through the euro)
  and the ECB day of the rate; one in the rent's currency has none. The
  rate is fetched in the form (`ecbRatesOnProvider`: Frankfurter's rates
  of the payment's date, not stored, not retried by itself) and shown as
  "= 9 807 kr at the ECB rate of 30 Nov 2026: 1 € = 11.208 kr"; lists
  show "ECB 1 € = 11.208 kr", with the rate's day when it isn't the
  payment's ("… of 27 Nov"). An edited payment keeps its saved rate while
  its date, currency and its rent's currency stay (a new amount is
  converted at it: no request); otherwise it's fetched for the new date.
  When the rate can't be fetched the form says why with "Try again", and
  Save does nothing.
- A new payment starts in the currency of its rent's latest payment (else
  the rent's); picking another rent in its dropdown doesn't change the
  currency. Its date can't be in the future; it can be before the rent's
  first month (it's paid ahead).
- Until the chip is used, Rent is shown in the currency of the rent with
  the latest payment (else the first rent's, else EUR),
  `rentCurrencyProvider`; the pick is kept in the database
  (`rentSettings`). `ratesNeededProvider` includes Rent (a rent not in the
  picked currency).
- What a payment's row and its delete question say (`paymentAmount`) and
  its month's total (`paymentsTotal`) are in
  `rent_screen/payment_amounts.dart`: the total is to the cent when every
  payment in it was made in the currency shown, else in whole units. The
  charts draw a payment as the Months tab counts it: what it came to in
  the rent's currency, at today's rate.
- The line under the Rent tab's card says "Charged in SEK · …" (it was "In
  SEK · …"), as the amounts above it can be in euros now.
- A rent's first month can be in the future (it "Starts Jan 2027"; its
  card says what it costs from then), and starts on this month in the
  form; its last month and a change's month can be any later month (the
  pickers reach 50 years ahead). The first month can't move to or past
  its first change, nor past its last month; the last month's picker
  starts at the first month. A change's month is after the first month and
  not after the last (a one-month rent can't change: edit the rent); a new
  change starts on next month. A month with a change says so ("January
  2027 has a change already; edit that one instead.") and Save waits. A
  change dated on or before the first month (only an import could bring
  one) doesn't count, and the import leaves such ones out.
- Money paid beyond everything due is "paid ahead" until the last month
  has come, "overpaid" after (the rent card and the Months tab); "X of Y
  paid" counts only what's due (`paidOfDue`).
- The overview's rent card names up to three unpaid months, newest first,
  then "2 more months unpaid, since Jan 2026"; the paid-off months (always
  the oldest, as payments fill them first) are one range, "Paid in full:
  Sep 2026 – Nov 2026".
- The Months tab is the card, then the charts ("Add chart" until there's
  one), then the months, one card a year headed by the year and its rent,
  as Stocks and Finances put a card, charts, then the list.
- The Rent tab's first row (the first month's rent) has a ⋮ with Edit
  only, which opens Edit rent; changes after the last month say "After
  the last month". Edit rent's rent field says "From the first month until
  <first change>, when it changes" when there's a change.
- Rent's charts: Rent and paid draws the running totals (rent amber, paid
  indigo) as Projects' Earned and paid does; Paid per month and Rent per
  month are the shared `MoneyPerMonthChart` (which moved out of Projects'
  charts); Per year is each year's rent as a bar, with what was paid in it
  ("2026 so far" outlined).
- Rent's forms have Save at the bottom, like the app's other forms (the
  mockup drew it in the app bar). A new rent opens its page after Save;
  the other forms close back to where they were opened. A rent's page
  keeps its tab under a form; opened directly, it opens on Payments under
  `…/:rentId/payments/…` and on Rent under `…/:rentId/changes/…`.
- Rent's import names up to three new rents and charts, the months of the
  rent changes and payments it adds ("7 payments, Jul 2026 – Nov 2026"),
  and what it leaves out: a change for a month its rent has another for
  here (or not after the rent's first month here), a rent's payments and
  changes when the rent is in another currency here than in the backup
  ("Studio's 4 payments, as it's in SEK on this device and in EUR in the
  backup."), and charts whose screen shows their kind. Reading is strict:
  a last month before the first, a change not after its rent's first
  month or in a month that has another, a payment converted though it's
  in its rent's currency (or not though it isn't) make the file damaged.
- Shared now (a second utility needed them): `fillInOrder`
  (`models/shared/fill_in_order.dart`), `DatedAmount`, `runningTotal`,
  `monthlyTotals`, `totalFrom` (`models/shared/dated_amounts.dart`),
  `MoneyPerMonthChart` and `chartMonths`
  (`ui/widgets/shared/money_per_month_chart.dart`). `MonthField` got a
  `label`, an earliest month (`first`), `helperText` and an optional month
  (`onCleared`, `emptyText`: a ✕ empties it); `CurrencySwitch` can be
  locked (`enabled`); `RowMenu`'s Delete is optional. Since 2026-12-27 also
  `ShownMoney` (it was Projects' `CompanyMoney`), given by
  `shownMoneyProvider`, and `NameTitle`.
- Cars' tile is a car (`Icons.directions_car_outlined`), "Kilometers and
  tyres". No version went up when Cars came: its stores were new (as with
  Finances, Projects and Rent).
- Kilometers have one decimal at most everywhere (a month's km, a set's
  "already done", a fitting's km before; whole until 2026-12-03). The
  fields take digits, a point or a comma (and spaces), with the decimal
  key on phones, like the app's other number fields; `parseKm`
  (`models/cars/km.dart`: `parseDecimal`, then one decimal at most) reads
  them, and anything else says "Enter a number with one decimal at most,
  like 1250.5" (940.5 for the km before, 12000.5 for already done). An
  edited field starts from `Formats.input` (1480.5; 1480,5 in el_GR).
- Km are doubles, so wherever they're added up or taken from each other
  and then compared, shared out or kept, they're rounded back to one
  decimal (`sumKm`, `roundKm`): in doubles 0.1 + 0.7 is
  0.7999999999999999 (a month of 0.8 km whose fittings say 0.1 and 0.7
  before them would leave a sliver to the set put on last) and 1390 −
  940.2 is 449.79999999999995. `KmSummary`, `CarWork` (shares, a set's
  km, "this season", the tyre line), `kmYears`, the forms' checks and the
  charts' totals all do. They're stored as JSON numbers as before (a
  whole km is now written 600.0, as the app's other doubles are), so
  nothing needed a migration.
- `Formats.km` writes the decimal only when there is one (1,480 km,
  1,480.5 km; 1 480,5 km in sv_SE), rounding averages to it ("1,344.4 km
  a month"); chart axes stay whole (`axisNumber`).
- A car's cost is always saved with its conversion into the other of
  EUR | SEK (`FinanceCurrency.other`): `EcbConversion` (Rent's
  `RentConversion`, moved to `models/shared/ecb_conversion.dart` now that
  two utilities use it), fetched for the purchase date with
  `ecbRatesOnProvider` as Rent's payment form does. An edited car keeps
  its saved rate while its purchase date and currency stay (a new cost is
  converted at it: no request). The car's page shows "289 000 kr =
  25 287,50 €" and "At the ECB rate of 13 Mar 2026: 1 € = 11,428571 kr".
- The licence plate is required, free text typed in capitals, shown as a
  small plate (`PlateChip`: a strip in the primary color and the text in
  a frame). Names needn't be unique.
- A car's purchase date can't be after its first month of km or its first
  fitting: the date picker stops there and says so ("Not after …, as its
  kilometers or tyres start then.").
- A new month of km starts on the month after the car's latest one (this
  month at most), or on last month when it has none, never before the
  month it was bought (`CarWork.nextMonth`); picking another car in the
  form starts a new month on that car's. A month with km says "October
  2026 has km already; edit that one instead." and Save waits; a month
  before the purchase says so too.
- A month's km are shared out by `CarWork.sharesOf`: each fitting in it
  gives the set it took off its km before, and the set on at the month's
  end gets the rest (never below 0, none while the month has no km). A
  fitting's km before count for the set that came off even while its
  month has no km yet. Months before the car's first fitting count for no
  set ("Other tyres", grey, in Km per month by tyres). The km form says
  "Summer tyres 1,000 km before 28 Oct · winter tyres 400 km" for a month
  with fittings, else "On the winter tyres (Nokian Hakkapeliitta R5)"; a
  month's row in the list shows the split only when it has more than one
  part.
- Fittings: the km-before field ("Km in October before",
  `KmBeforeField`, shared by Fit tyres and Add tyres) shows when the date
  isn't a month's 1st nor the day the car was bought, and is required then
  (0 allowed; saved as 0 when not asked). With the month's km known it's
  at most the month's km less what its other fittings say ("November has
  1,500 km in all; it can't be more."). A day with a fitting says "28 Oct
  2026 has a fitting already; edit that one instead."; a set already on
  then says "The … are on the car then already."; Save waits for both.
  Fit tyres starts on today and on a current set that isn't on today
  (summer, winter, all-year), and lists the current sets (and an edited
  fitting's own set); it says the month's split as you type once the month
  has km ("November: 1,500 km · winter 1,200 km · summer 300 km").
- Add tyres starts on the kind in its path (`tyres/new/winter`: a kind
  card's Add or New tyres), else the first kind without a set; "Fitted on (optional)" starts
  empty ("Not fitted yet"). A new set and its first fitting are saved
  together (`CarsRepository.addTyre(tyre, fitting: (id) => …)`). It says
  what happens to the kind's current set: "These replace the … (9,100 km),
  which move to past tyres." or, fitted before it, "These go to past
  tyres, as the … were first fitted later." Edit tyres has no Fitted on
  ("When they're on the car is in the Fittings list.").
- "Current" isn't stored: `CarWork.current` picks, per kind, the set with
  the latest first fitting, a set not fitted yet counting as newer (the
  last added first); deleting a new set makes the previous one current
  again. Past sets are listed the latest used first, with "Mar 2024 – Apr
  2025" (or "Never fitted").
- "This season" (the On the car card) is the set's km since its latest
  fitting. A kind's card says "On since 28 Oct", "Off since 28 Oct" (the
  day after its last stint) or "Not fitted yet"; dates in this year leave
  the year out (`Formats.shortDate`).
- Until the chip is used, Cars' totals are in the currency of the car
  bought last (else EUR); the pick is kept in the database
  (`carsSettings`). Cars needs no rates of today (`ratesNeededProvider`
  doesn't include it): every cost has its own.
- "A month on average" is over the months with an entry, in the cards,
  Km per month's line and Km per year ("1,344 km a month · 9 months",
  the count when it isn't 12). The totals card's "November 1,850 km" is the
  latest month with km of any car ("November 2025 …" when it isn't this
  year's).
- Cars' charts: Km per month is the shared `MonthBarChart` (amber), with
  the period's km and a month on average; Km per year is `YearRow`s
  ("2026 so far" outlined); Total km over time a monthly `DateLineChart`
  (each month on its 1st with the total so far), with the period's km and
  the total; Km by car a ring and a list as Projects' Hours by project.
  The tyre charts (`ui/widgets/shared/tyre_charts.dart`, `tyreColor`): Km
  per tyre set is a bar a set (current by kind, then past), its
  already-done km lighter; Tyre km over time a line a set that was on in
  the period, rising through each share and flat between
  (`CarWork.tyreLine`); Km per month by tyres stacked bars
  (`_StackedMonthBars`, its tooltip naming each part); Tyres on the car a
  track a set with its stints and four dates below.
- A car's page FAB follows its tab: Add km on Kilometers; on Tyres, Fit
  tyres, or Add tyres while the car has no set. A kind card's ⋮ has Edit,
  "New <kind> tyres" and Delete; past sets, months and fittings have the
  shared `RowMenu`. The page opens on Tyres under `…/:carId/tyres/…` and
  `…/:carId/fittings/…`, so closing those forms leads back there.
- The delete questions: a car names its months of km, tyre sets and
  fittings; a month "Delete this month?" with "November 2026 · 1,500 km";
  a set names its fittings ("the tyres on before each one stay on until
  the next fitting"); a fitting says which tyres stay on then.
- Cars' import names up to three new cars, tyre sets and charts ("1
  chart: Km per tyre set on Volvo V60's Tyres tab"), the months of the km
  and fittings it adds, and what it leaves out: a month of km or a fitting
  whose car has another for that month or day here, or from before the
  car was bought as it is here. Reading is strict: a month before its car
  was bought or one its car has twice, km with more than one decimal
  (they had to be whole until 2026-12-03), a fitting before its car was
  bought, on a day its car has another, or of another car's tyres, a
  chart of another tab's kinds make the file damaged.
- Shared now: `EcbConversion` (above), `FinanceCurrency.other`,
  `Formats.km` (1,480 km, 1,480.5 km) and `Formats.shortDate`,
  `readOneDecimal` (backups' km; `readWhole` while they were whole);
  `DateField` got an earliest date (`first`), an optional date
  (`onCleared`, `emptyText`: a ✕ empties it) and `errorText`, like
  `MonthField`.

## Architecture

```text
lib/
  main.dart             path URLs, loads preferences and opens the
                        database (together; opening it runs the
                        migrations an older one needs), ProviderScope
  src/
    app.dart            MaterialApp.router: themes, theme mode, router;
                        listens to the utilities' startupProviders
    utils/              small helpers: formatting.dart (Formats,
                        parseDecimal, joinWithAnd), ids.dart (newUuid),
                        text.dart (singleSpaced), cents.dart (toCents)
    models/             every model, one per file, and the calculations
                        with their results, in a folder per utility:
      shared/           LocalDate, YearMonth, ChartPeriod, FxRates (+
                        toEuro, convertMoney), FinanceCurrency (Finances',
                        Projects', Rent's and Cars' SEK | EUR),
                        EcbConversion (an amount converted at a day's ECB
                        rate: Rent's payments, Cars' costs), Utility (+ its
                        home order), BackupFile (+ BackupException),
                        backup_json.dart (strict reading of a part),
                        fill_in_order.dart (fillInOrder: a payment
                        between Projects' projects, Rent's payments
                        between months), dated_amounts.dart
                        (DatedAmount, runningTotal, monthlyTotals,
                        totalFrom: their charts), ShownMoney (their
                        money written in the chip's currency)
      stocks/           Stock, Purchase, Quote, Split, PriceHistory,
                        Projection (+ GrowthMethod), ChartSpec (+
                        ChartScope, ChartKind), StocksBackup (+
                        StocksData, StocksImport, …), SymbolMatch,
                        YahooChart, YahooException; holdings.dart
                        (StockHolding, Portfolio, …),
                        projection_math.dart, earnings.dart,
                        yearly_earnings.dart, chart_series.dart
      finances/         Balance, Salary, FinancesSettings, FinanceChart
                        (+ FinancesTab, FinanceChartKind), FinancesBackup
                        (+ FinancesData, FinancesImport);
                        finances_math.dart (FinanceConverter,
                        SavingsMonth, SavingsTotal, SalaryTotal,
                        FinancesFigures, …)
      projects/         Company, Project, HoursEntry, Payment (+
                        PaymentProject: a project it belongs to),
                        ProjectsSettings, ProjectsChart (+ ProjectsScope,
                        ProjectsChartKind), ProjectsBackup (+
                        ProjectsData, ProjectsImport, BackupProject, …);
                        projects_math.dart (priceOf, CompanyWork,
                        CompanyStatus, ProjectStatus, PaymentPlan (a
                        payment being added or edited) + PaymentPart,
                        connectWaiting, ProjectsSeries, yearlyTotals,
                        ProjectsFigures, …)
      rent/             Rent, RentChange, RentPayment (+ RentConversion),
                        RentSettings, RentChart (+ RentScope,
                        RentChartKind), RentBackup (+ RentData,
                        RentImport, BackupRentChange, …); rent_math.dart
                        (RentWork, RentStatus, MonthStatus,
                        RentPaymentEffect, RentSeries, rentYears,
                        RentTotals, RentFigures, rentsWork)
      cars/             Car, CarKm, TyreSet (+ TyreKind), TyreFitting,
                        CarsSettings, CarsChart (+ CarsScope,
                        CarsChartKind), CarsBackup (+ CarsData,
                        CarsImport, BackupCarKm, BackupTyreSet,
                        BackupFitting, CarsLeftOut, …); km.dart
                        (roundKm, sumKm, parseKm: km have one decimal);
                        cars_math.dart (KmSummary, TyreShare, TyreStint,
                        CarWork, carsWork, KmYear, kmYears, CarsTotals,
                        CarsFigures)
    repositories/       every repository, on AppDatabase (AppPreferences
                        on shared_preferences):
      shared/           HomeRepository (the home list), ExchangeRates
                        (the latest ECB rates), AppPreferences (the
                        theme)
      stocks/           StocksRepository (the user's Stocks data),
                        PriceCache (what Stocks' refreshes fetched)
      finances/         FinancesRepository (the user's Finances data)
      projects/         ProjectsRepository (the user's Projects data)
      rent/             RentRepository (the user's Rent data)
      cars/             CarsRepository (the user's Cars data)
    providers/          every provider, notifier and action class:
      shared/           database_provider, preferences_providers (theme
                        mode), formats_providers, today_providers,
                        router_provider, utilities_providers (the
                        `utilities` list, utilitiesProvider,
                        startupProviders, backupSectionsProvider,
                        backupSummaryProvider), home_providers
                        (HomeUtilities), backup_providers (BackupActions,
                        PendingImport, backupFilesProvider),
                        exchange_rates_providers (exchangeRatesProvider,
                        frankfurterProvider, fxRatesProvider,
                        ecbRatesOnProvider: a date's rates), ecb_rates
                        (EcbRates, ratesNeededProvider: the ECB rates for
                        Finances, Projects and Rent),
                        shown_money_provider (shownMoneyProvider: the
                        ShownMoney of an own and a picked currency)
      stocks/           stocks_providers, price_refresh (PriceRefresher),
                        stock_actions (StockActions),
                        stocks_backup_section (StocksBackupSection)
      finances/         finances_providers (balances, salaries, charts,
                        the totals' currency, financesFiguresProvider),
                        finance_actions (FinanceActions),
                        finances_backup_section (FinancesBackupSection)
      projects/         projects_providers (companies, projects, hours,
                        payments, charts, the chip's currency,
                        companyMoneyProvider, projectsFiguresProvider,
                        projectsSeriesProvider),
                        project_actions (ProjectActions),
                        projects_backup_section (ProjectsBackupSection)
      rent/             rent_providers (rents, changes, payments, charts,
                        the chip's currency, rentMoneyProvider,
                        rentFiguresProvider, rentSeriesProvider),
                        rent_actions (RentActions),
                        rent_backup_section (RentBackupSection)
      cars/             cars_providers (cars, months of km, tyres,
                        fittings, charts, the totals' currency,
                        carsFiguresProvider), car_actions (CarActions),
                        cars_backup_section (CarsBackupSection)
    services/
      database/         all that knows the database engine:
                        app_database.dart (the interface: AppDatabase;
                        openAppDatabase, databaseName; exports
                        database_session.dart: DatabaseSession,
                        Collection, DataRecord, DataQuery),
                        sembast_database.dart (it on sembast, and
                        migrateDatabase: the migrations in sembast's
                        onVersionChanged), database_opener_io / _web,
                        memory_databases.dart (MemoryDatabases, for
                        tests)
      migrations/       the format the database and backups share:
                        migration.dart (Migration), migrations.dart
                        (migrations, schemaVersion, runMigrations),
                        memory_stores.dart (MemoryStores: a backup's
                        stores as a DatabaseSession), a file per
                        migration: v002_home_list.dart,
                        v003_other_savings.dart,
                        v004_payment_projects.dart,
                        v005_archived_projects.dart
      backup/           backup_codec.dart (decodeBackup, encodeBackup,
                        migrateBackupStores, firstBackupVersion),
                        backup_files.dart (BackupFiles: share sheet, Save
                        dialog on Linux, file picker), backup_section.dart
                        (BackupSection / SectionImport: a utility's
                        stores)
      prices/           yahoo_finance.dart (YahooFinance: search, chart),
                        frankfurter.dart (Frankfurter: the latest ECB
                        rates, and a date's)
      routing/          app_routes.dart (every screen's route),
                        stocks_routes.dart, finances_routes.dart,
                        projects_routes.dart, rent_routes.dart,
                        cars_routes.dart
    ui/
      screens/          every screen: home_screen (launcher grid, ⋮ Move
                        left / Move right / Remove from home, the dashed
                        Add tile), add_utilities_screen, settings_screen,
                        not_found_screen, stocks_screen (overview),
                        stock_screen, add_stock_screen,
                        purchase_form_screen, projection_form_screen,
                        finances_screen (Savings and Salary tabs),
                        balance_form_screen, salary_form_screen,
                        projects_screen (overview), company_screen
                        (Projects, Hours and Payments tabs; CompanyTab),
                        project_screen, company_form_screen,
                        project_form_screen, hours_form_screen,
                        payment_form_screen, rents_screen (Rent's
                        overview), rent_screen (Months, Payments and Rent
                        tabs; RentTab), rent_form_screen,
                        rent_change_form_screen, rent_payment_form_screen,
                        cars_screen (Cars' overview), car_screen
                        (Kilometers and Tyres tabs; CarTab),
                        car_form_screen, car_km_form_screen,
                        tyre_form_screen, fitting_form_screen
      widgets/
        shared/         widgets of more than one screen:
                        CenteredListView, EmptyState, confirmDelete /
                        confirmDiscard / confirmAction, UtilityIcon,
                        RefreshStatus +
                        ProblemBanner, ChartsAndProjections,
                        ChartsEditor (+ pickChart: the Edit mode),
                        ChartsSection (Stocks' charts), ProjectionsCard,
                        DateLineChart (+ ChartLegend, ChartMessage),
                        EmptyChartMessage, YearBar, YearRow,
                        MonthBarChart, PeriodLine, CurrencyChip,
                        RatesNote, and the Stocks chart widgets (value,
                        purchase, yearly earnings, allocation,
                        projections); MonthField, CurrencySwitch (the
                        Finances, Projects and Rent forms), DateField;
                        Projects' and Rent's: PaidBar, RowMenu (⋮ Edit /
                        Delete), MoneyPerMonthChart (+ chartMonths),
                        NameTitle (a long name in the app bar);
                        Projects': ProjectsCurrencyChip (on its three
                        pages), HoursList (lines of hours by month),
                        ProjectMenu (a project's ⋮, with the archive
                        question), projectState ("€370 left"), RowLock
                        (instead of a ⋮ when something's archived),
                        ArchivedNotice (instead of a locked form),
                        ProjectsChartsSection (+ AddProjectsChartButton),
                        the Projects charts, projects_deletes.dart (the
                        delete questions, paymentProjects); Rent's:
                        RentCurrencyChip (on its two pages),
                        RentChartsSection (+
                        AddRentChartButton), rent_charts.dart
                        (RentAndPaidChart, RentPerYearChart); Cars':
                        CarsChartsSection (+ AddCarsChartButton),
                        cars_charts.dart (KmPerMonthChart, KmPerYearChart,
                        TotalKmChart, KmByCarChart), tyre_charts.dart
                        (tyreColor, KmPerTyreSetChart, TyreKmChart,
                        KmByTyresChart, TyreTimelineChart), KmBeforeField
                        (the two Cars forms), PlateChip
        settings_screen/  BackupCard
        stocks_screen/  OverallCard, StockCard
        stock_screen/   PurchaseRow
        finances_screen/  SavingsCard, SalaryCard, BalanceRow /
                        SalaryRow, FinanceChartsSection, the savings and
                        salary charts
        projects_screen/  ProjectsTotalsCard, CompanyCard
        company_screen/  ProjectRow, ArchivedProjectRow, PaymentsList
        rents_screen/   RentTotalsCard, RentCard
        rent_screen/    RentMonthsList, RentPaymentsList,
                        RentChangesCard, payment_amounts.dart
                        (paymentAmount, paymentsTotal), rent_deletes.dart
                        (the delete questions)
        cars_screen/    CarsTotalsCard, CarCard
        car_screen/     KmMonthsList, tyre_cards.dart (OnTheCarCard,
                        TyreKindCard, PastTyresCard), FittingsList,
                        car_deletes.dart (the delete questions,
                        sharesLine)
      theme/            app_theme.dart: buildAppTheme, AppPalette,
                        FinanceColors (gain / loss ThemeExtension)
tool/app_icon/          icon generator (a test, so dart:ui can draw)
assets/icon/            icon sources (generated; inputs of
                        flutter_launcher_icons)
web_dev_config.yaml     dev server proxy for /yahoo/
```

### Where things go

- `models/`, `repositories/` and `providers/` each have a folder per
  utility (`stocks/`, `finances/`, `projects/`, `rent/`, `cars/`) for what
  only that utility uses, and `shared/` for what more than one utility or
  the app itself uses (dates, months, chart periods, the ECB rates and a
  conversion at one, the SEK | EUR currency and money written in the
  picked one, home, backup, preferences, the router, the list of
  utilities). A file moves to `shared/` once a second utility needs it; a
  new utility gets its own folder in each.
- `models/`: every model (a file per concept), and the calculations that
  produce models; `utils/`: small helpers models and others share.
- `repositories/`: every repository; they read and write through the
  models and `AppDatabase`, never sembast.
- `providers/`: every provider, notifier and action class.
- `services/database/`: everything that knows the database engine. To
  change the engine, implement `AppDatabase` anew there; nothing else
  changes. `services/migrations/` holds the changes of the format the
  database and backups share (engine-neutral: they see a
  `DatabaseSession`). `services/backup/`, `services/prices/` and
  `services/routing/` hold the backup's files, the web APIs, and the
  routes.
- `ui/screens/`: every screen; `ui/widgets/shared/`: widgets of more than
  one screen; `ui/widgets/<screen>/`: one screen's widgets (a private
  widget used only inside one file stays in it); `ui/theme/`.
- Imports go one way: `ui` → `providers` and `models` (never repositories
  or services); `providers` → repositories, services, models;
  `repositories` → models and `services/database`; `services` → models
  (routing → the screens); `models` → `utils`. A utility's folders import
  their own utility's and `shared/` ones, never another utility's;
  `shared/` imports no utility's, except
  `providers/shared/utilities_providers.dart` (every utility's entry,
  start-up providers and backup part) and `providers/shared/ecb_rates.dart`
  (whether Finances, Projects or Rent needs the rates).

### Database

One database, `just_utilities.db` (app support directory; IndexedDB on
web), at `schemaVersion` (stored with it): the newest migration's
version, now 5, which backups share. Its collections are `home` (see
Home), Stocks' (see Stocks data), Finances' (see Finances data),
Projects' (see Projects data), Rent's (see Rent data), Cars' (see Cars
data) and the shared `fxRates` (see Exchange rates). The stored JSON is the on-device format, read and written
only through the models. Repositories see it as `AppDatabase`
(`services/database/app_database.dart`): named collections
(`Collection<int>` or `Collection<String>`) of JSON records, with `get`,
`find` / `findNow` (a `DataQuery`: one field equal to a value, sorted by
fields or the key), `add` (int keys picked by the database), `put`,
`delete`, `deleteWhere`, `watch` / `watchRecord` streams and
`transaction`. `SembastAppDatabase` implements it; nothing outside the
folder imports sembast.

To change the format, add a migration: a new file in
`lib/src/services/migrations/` named after its version (`v006_….dart`),
holding a `Migration(version: 6, migrate: …)` whose comment says exactly
what it changes, appended to `migrations`; the version of the database
and of backups follows (`schemaVersion`), and tests go in
`test/services/migrations_test.dart` (on a database and on a backup's
stores, expecting the same records). `openAppDatabase` gives
`migrateDatabase` to sembast's `onVersionChanged`: a database saved at an
older version runs every migration after its version, in order
(`runMigrations` on a `SembastSession`), in the transaction that opens it
and saves the new version (all or nothing); a new database runs none.
`decodeBackup` runs the same ones on an older backup's stores
(`migrateBackupStores`, on `MemoryStores`). A migration works on the raw
records of its time (store and field names), never through today's
models, so it keeps doing the same thing however the models change.

### Home

The home list is the `home` store of the app's database
(`HomeRepository`): one record per utility on home, keyed by the
utility's id, its value `Utility.toJson()`: `{order: n}` (0 for the first
tile). `homeUtilitiesProvider` (`HomeUtilities`) reads it synchronously
when it's first read (`findSync`: sembast keeps everything in memory once
open), so home and the router's redirect have it at the first frame; then
it keeps the list (each utility with its `order`), adds, moves and
removes (deleting the utility's data through its `Utility.deleteData`),
and saves each change. Migration 2 made the store (a version 1 database
gets Stocks on home when it has data); a new database starts with an
empty home. The preferences keep only the theme.

### Stocks data

`deleteAll` (Remove from home, with `PriceCache.deleteAll`) empties
Stocks' stores:

- `stocks` (int key): `{symbol, name, exchange, currency}`; no uuid (a
  stock is the same everywhere by its symbol).
- `purchases` (int key): `{uuid, stockId, date: 'yyyy-MM-dd', amount,
  shares}`; the price is never stored (amount ÷ shares). Sorted by date,
  then key. `deleteStock` deletes the stock's purchases, projections and
  chart list in the same transaction.
- `charts` (string key `overview` or `stock:<id>`): `{charts: [{uuid,
  kind, period}]}` (`ChartKind` / `ChartPeriod` names), a screen's charts
  in order; no record is no charts, as every screen starts. A kind this
  version doesn't know is skipped.
- `projections` (int key): `{uuid, name, stockId (null: the overall),
  targetDate, method: 'holdingTime' | 'totalReturn' | 'fixedRate',
  fixedRate (a fraction: 0.08 is 8 %), monthly}`.
- `quotes` (symbol key): `{symbol, currency, price, previousClose,
  marketTime, fetchedAt}`, times as epoch ms (UTC).
- `priceHistory` (symbol key): `{currency, from, closes: {'yyyy-MM-dd':
  close}}` (split-adjusted closes).
- `splits` (symbol key): `{splits: [{date, numerator, denominator}]}`.

`StocksRepository` holds the user's data: stocks, purchases, charts and
projections (what a backup exports);
`PriceCache` holds what refreshes fetched (`savePrices` writes a symbol's
quote, history and splits in one transaction; `forget(symbol)` drops them).

### Exchange rates

`fxRates` (key `latest`): `{date, perEuro: {code: rate}, fetchedAt}`, the
latest ECB rates (`ExchangeRates`, `fxRatesProvider`), shared by Stocks'
overall and what Finances, Projects and Rent show. They can be fetched
again, so they aren't in a backup, and removing a utility keeps them.
`PriceRefresher` saves them when a stock isn't in €, `EcbRates` when
Finances, Projects or Rent needs them (`ratesNeededProvider`). A date's
rates (`ecbRatesOnProvider`, for a Rent payment in its rent's other
currency and a car's cost on its purchase date) aren't stored: the payment
or the car keeps the rate it was converted at (`EcbConversion`).

### Finances data

`FinancesRepository.deleteAll` (Remove from home) empties Finances'
stores:

- `balances` (int key): `{uuid, month: 'yyyy-MM', amount, currency: 'SEK'
  | 'EUR', otherSavings, oneOff, note}`, sorted by month, then key; one a
  month (the forms and the import see to it). `otherSavings` (0 or more,
  in the balance's currency; since version 3) counts in the month's
  savings, not in the balance.
- `salaries` (int key): `{uuid, month, net, gross, currency}`; the tax is
  never stored (gross − net). One a month.
- `financesCharts` (string key `savings` or `salary`): `{charts: [{uuid,
  kind, period}]}` (`FinanceChartKind` / `ChartPeriod` names), a tab's
  charts in order; a kind this version doesn't know is skipped.
- `financesSettings` (key `settings`): `{currency}`, the totals' currency
  once picked on the chip.

`financesFiguresProvider` gives `FinancesFigures`: the balances and
salaries as typed, and in the totals' currency (`savings`, `pay`: null
while a rate is missing). The cards and charts work from it with
`models/finances/finances_math.dart` (`SavingsTotal`, `savingsYears`,
`SavingsSummary`, `SalaryTotal`, `salaryYears`, `SalarySummary`,
`shareOfNetPayByMonth`, `monthInPeriod`), checked in
`test/finances/finances_math_test.dart` with made-up figures (the user's
own were checked once against the sheets, with a temporary test reading
the import file). Changes go through `FinanceActions`
(`financeActionsProvider`); `FinanceChartsSection` hosts a tab's charts in
the shared `ChartsEditor`. Routes (nested under `/finances`):
`balances/new`, `balances/:balanceId`, `salaries/new`,
`salaries/:salaryId`; ids that aren't numbers show "Page not found", ids
that aren't there "This balance / salary isn't here".

### Projects data

`ProjectsRepository.deleteAll` (Remove from home) empties Projects'
stores:

- `companies` (int key): `{uuid, name, currency: 'SEK' | 'EUR'}`, in the
  order they were added.
- `projects` (int key): `{uuid, companyId, name, start: 'yyyy-MM-dd',
  rate, fixedPrice, archived}`, exactly one of `rate` (by the hour) and
  `fixedPrice` set, the other null; in the company's currency. `archived`
  (since version 5) is the day it was archived, null while it's open.
- `hours` (int key): `{uuid, projectId, date, hours, task}`, sorted by
  date, then key; what a line costs is never stored (hours × the
  project's rate, so a new rate re-prices them all).
- `payments` (int key): `{uuid, companyId, date, amount, projects:
  [{projectId, amount}]}`, sorted by date. `projects` (since version 4)
  are the company's projects it belongs to, each once, in the order it pays
  them, with what each gets (to the cent): `amount` in all, or less (or an
  empty list) only while the company has no open project.
- `projectsCharts` (string key `overview`, `company:<id>` or
  `project:<id>`): `{charts: [{uuid, kind, period}]}`
  (`ProjectsChartKind` / `ChartPeriod` names), a screen's charts in order.
- `projectsSettings` (key `settings`): `{currency}`, the currency every
  amount is shown in, once picked on the chip.

`deleteProject` deletes the project's hours, its page's charts and what was
paid for it (its payments, and its part out of shared ones:
`Payment.without`) in one transaction; `deleteCompany` its projects (so),
payments and page's charts. `saveProject` moves a project's payments along
when its company changed (`Payment.movedWith` splits shared ones);
`archiveProject(id, date)` sets or clears the day. Adding or moving a
project, unarchiving one and an import connect money that waited for a
project (`connectWaiting`). What each project has paid isn't stored apart
from the payments: `CompanyWork.statusOn(date)`
(`models/projects/projects_math.dart`) works out each project's price by
then (`priceOf`: hours × rate, or the fixed price once started) and adds up
its parts of the payments up to then. That gives `CompanyStatus` (`open`
and `archived` projects, `owed`, `paidOfPrice`, `ahead`, `paymentsOf` a
project, `archivedOf` a payment: what locks it) and `ProjectStatus` (price,
paid, `left`, `ahead`, `paidInFull`, `canArchive`). The payment form works
from a `PaymentPlan` (the company's status and the payment's uuid):
`choices` (the projects it can go to, each with what it owes without the
payment), `split(amount, picked)` (each one it reaches or that's ticked as
a `PaymentPart`: what it gets, and what's left or ahead then) and `saved`
(the same of the split saved). `connectWaiting` splits the same way
(`_split`, on the shared `fillInOrder`), and migration 4 too, on raw
records. `projectsFiguresProvider`
gives `ProjectsFigures`: every company's work and status today, each in
its own currency, and the overview's totals and chart series in the chip's
(null while a rate is missing). The pages write a company's money with
`companyMoneyProvider(company.currency)` (`ShownMoney`: `amount`, `exact`
(an hour's price), `needsRate`, `waiting`, and `shown` and `factor`: the
currency and what amounts are multiplied by), which the forms don't use;
`projectsSeriesProvider(scope)` is a screen's `ProjectsSeries` (hours,
earned and paid as dated amounts), its money × that same factor. Checked in
`test/projects/projects_math_test.dart` with made-up figures (the user's
own were checked once against the sheets: see Implementation choices).
Changes go through `ProjectActions` (`projectActionsProvider`). Routes
(nested under `/projects`): `hours/new`, `companies/new`,
`companies/:companyId` (+ `edit`, `projects/new`, `hours/new`,
`hours/:entryId`, `payments/new`, `payments/:paymentId`) and
`companies/:companyId/projects/:projectId` (+ `edit`, `hours/new`,
`hours/:entryId`); ids that aren't numbers show "Page not found", ids
that aren't there "This company / project / payment isn't here" or
"These hours aren't here".

### Rent data

`RentRepository.deleteAll` (Remove from home) empties Rent's stores:

- `rents` (int key): `{uuid, name, currency: 'SEK' | 'EUR', firstMonth:
  'yyyy-MM', lastMonth (null while it goes on), amount}`, in the order
  they were added; `amount` is the rent a month from the first month
  until its first change.
- `rentChanges` (int key): `{uuid, rentId, month, amount}`, sorted by
  month, then key: the rent from that month on, in the rent's currency;
  one a month, after the first month.
- `rentPayments` (int key): `{uuid, rentId, date, amount, currency,
  converted, rate, rateDate}`, sorted by date. `converted` (to the cent),
  `rate` (the rent's currency per one of the payment's) and `rateDate`
  (the ECB day of the rate) are set exactly when `currency` isn't the
  rent's, else null.
- `rentCharts` (string key `overview` or `rent:<id>`): `{charts: [{uuid,
  kind, period}]}` (`RentChartKind` / `ChartPeriod` names), a screen's
  charts in order.
- `rentSettings` (key `settings`): `{currency}`, the currency every amount
  is shown in, once picked on the chip.

`deleteRent` deletes the rent's changes, payments and page's charts in
the same transaction. Months aren't stored: `RentWork.monthsBy(date)`
(`models/rent/rent_math.dart`) gives the months due by a day (the first
month to that day's month, or the last month), `rentOf(month)` each
month's rent (the latest change on or before it), and `statusOn(date)`
fills the months oldest first with the rent's payments up to then (each
in the rent's currency: `RentPayment.inRent`) through `fillInOrder`,
giving `RentStatus` / `MonthStatus` (due, paid, unpaid, `ahead`,
`paidInFull` months, `effectOf` a payment). `rentFiguresProvider` gives
`RentFigures`: every rent's work and status today (`todayProvider`, so a
new month appears on its 1st), each in its own currency, and the
overview's totals and chart series in the chip's (null while a rate is
missing). The pages write a rent's money with
`rentMoneyProvider(rent.currency)` (`ShownMoney`, as Projects' do), which
the forms don't use; `rentSeriesProvider(scope)` is a screen's
`RentSeries` (each month's rent on its 1st, payments on their days), a
rent's × that same factor. Checked in `test/rent/rent_math_test.dart`
with made-up figures. Changes go through `RentActions`
(`rentActionsProvider`). Routes (nested under `/rent`): `new`,
`payments/new` and `:rentId` (+ `edit`, `payments/new`,
`payments/:paymentId`, `changes/new`, `changes/:changeId`); ids that
aren't numbers show "Page not found", ids that aren't there "This rent /
payment / change isn't here".

### Cars data

`CarsRepository.deleteAll` (Remove from home) empties Cars' stores:

- `cars` (int key): `{uuid, name, plate, bought: 'yyyy-MM-dd', cost,
  currency: 'SEK' | 'EUR', converted, rate, rateDate}`, in the order they
  were added. `converted` (to the cent) is the cost in the other currency,
  `rate` that currency per one of the cost's, `rateDate` the ECB day of
  the rate (the purchase date or the working day before); always set.
- `carKm` (int key): `{uuid, carId, month: 'yyyy-MM', km}`, sorted by
  month, then key; km with one decimal at most (whole until 2026-12-03,
  which needed no new version), one a month per car, not before the month
  it was bought.
- `carTyres` (int key): `{uuid, carId, kind: 'summer' | 'winter' |
  'allYear', name, dimension, earlierKm}`, in the order they were added;
  `earlierKm` is what they had done before (0 or more, one decimal at
  most). Which set is current isn't stored (see Implementation choices).
- `carFittings` (int key): `{uuid, carId, tyreId, date, kmBefore}`, sorted
  by date: the set `tyreId` (of the same car) on from `date` until the
  car's next fitting; one a day per car, not before it was bought.
  `kmBefore` is the km the car did in `date`'s month before it (one
  decimal at most; 0 on a month's 1st and on the purchase day).
- `carsCharts` (string key `overview`, `car:<id>` (the Kilometers tab) or
  `tyres:<id>` (the Tyres tab)): `{charts: [{uuid, kind, period}]}`
  (`CarsChartKind` / `ChartPeriod` names), a screen's charts in order;
  each screen takes only its kinds (`CarsScope.kinds`).
- `carsSettings` (key `settings`): `{currency}`, the totals' currency once
  picked on the chip.

`deleteCar` deletes the car's months, sets, fittings and both tabs'
charts in the same transaction; `deleteTyre` the set's fittings with it;
`addTyre` adds a set with its first fitting. Nothing is stored per month
or per set beyond that: `CarWork` (`models/cars/cars_math.dart`) works out
which set is on when (`onAt`, `stints`), each month's shares
(`sharesOf`, `shares`), a set's km (`tyreKm`, `seasonKm`, `tyreLine`) and
the current and past sets (`current`, `past`); `KmSummary` a car's (or
every car's) km by month, year and average. `carsFiguresProvider` gives
`CarsFigures`: every car's work, and the overview's totals in the totals'
currency (`CarsTotals`: each cost at its own rate, so nothing waits for
today's rates). Checked in `test/cars/cars_math_test.dart` with made-up
figures. Changes go through `CarActions` (`carActionsProvider`). Routes
(nested under `/cars`): `new`, `km/new` and `:carId` (+ `edit`, `km/new`,
`km/:kmId`, `tyres/new` (and `tyres/new/<kind>`), `tyres/:tyreId`,
`fittings/new`,
`fittings/:fittingId`); ids that aren't numbers show "Page not found",
ids that aren't there "This car / month / fitting isn't here" or "These
tyres aren't here".

### Prices

`priceRefreshProvider` (`PriceRefresher`) is in `startupProviders`, which
`JustUtilitiesApp` listens to, so it's created when the app starts and lives
as long as it: its `build()` starts one refresh. `refresh()` (the refresh
button, step 3) joins a refresh that's already running. Per symbol it asks
Yahoo for the chart (see Implementation choices for how far back), saves the
quote, the merged history and the splits, and records failures per symbol
(`PriceRefreshState.failures`, Yahoo's message); the ECB rates fail under
`PriceRefreshState.ratesKey`. The UI reads `stocksProvider`,
`purchasesProvider`, `quotesProvider`, `splitsProvider`, `fxRatesProvider`
and `priceHistoryProvider(symbol)` / `historiesProvider` (sembast streams),
and the derived `holdingsProvider` / `portfolioProvider`.

### Stocks screens

Routes (nested under `/stocks`): `/stocks` overview, `/stocks/add`,
`/stocks/:stockId`, `/stocks/:stockId/purchases/new`,
`/stocks/:stockId/purchases/:purchaseId`, and the projection form at
`projections/new` and `projections/:projectionId` under both `/stocks` and
`/stocks/:stockId` (so closing it leads back to the page it was opened
from); ids that aren't numbers show "Page not found", ids that aren't there
"This stock / purchase / projection isn't here". Screens navigate with
`context.go`, forms close with `context.pop()`.

- The screens read `holdingsProvider` / `portfolioProvider` and use
  `.value`, which keeps the last list while they recompute, so nothing
  flickers to a spinner on every database change.
- Changes go through `StockActions` (`stockActionsProvider`): `addStock`
  (stores the stock and the chart it was shown with; a symbol already there
  returns its stock), `deleteStock` (purchases and stored prices too),
  `savePurchase` (refreshes when the purchase is older than the stored
  history), `deletePurchase`, `saveCharts`, `saveProjection`,
  `deleteProjection`. Read it before an `await` or a navigation: a
  widget's `ref` can't be used once the widget is gone.
- `AddStockScreen` keeps its search in widget state: a counter drops
  answers to older searches; every match of an allowed kind
  (`holdableKinds`) loads its chart in parallel.
- `PurchaseFormScreen` finds the stock (and purchase) and builds
  `_PurchaseForm`, whose fields start from the purchase; `PopScope` with
  `canPop: !dirty` asks before leaving.
- Text: `Formats` (`formatsProvider`) writes every amount, percent, share
  count, date and time; never format numbers by hand.

### Holdings (`models/stocks/holdings.dart`)

- `adjustedShares(purchase, splits)`: shares × the ratio of every split
  dated **after** the purchase (a split's date is its ex-date, which already
  trades at the new count).
- `PurchaseResult`: shares now, buy price (amount ÷ shares now), value,
  profit, `profitFraction` = (price − buy price) ÷ buy price (the sheet's
  *Profit*).
- `StockHolding`: purchases in date order, shares, invested, value, profit,
  `profitFraction` = profit ÷ invested (the sheet's *Total Profit*),
  `dayChange` = shares × the session's change.
- `Portfolio`: totals in € at today's rates (`toEuro`; euros need no rate),
  `counted` / `missing`, day change. Checked against the sheet in
  `test/stocks/holdings_test.dart` (shares 69.42986965, invested 8,192.57,
  value 8,975.89 at 129.28).

### Charts, projections, yearly earnings

- A `ChartScope` (the overview, or a stock by id) keys what a screen shows
  under its cards: `chartSpecsProvider(scope)` (its charts),
  `projectionBaseProvider(scope)`, `yearlyEarningsProvider(scope)` and
  `valueSeriesProvider((scope, period))`. The overview's figures are in €
  (the stocks the overall counts, at today's rates), a stock's in its
  currency.
- `ChartsAndProjections(scope, currency, holding)` shows a screen's
  `ChartsSection` and `ProjectionsCard`, or "Add chart" (`addChart`, the
  sheet Edit uses too) / "Add projection" (`projectionsPath(scope)/new`)
  in place of the one that has nothing yet. `ChartsSection` builds each
  `ChartKind`'s widget (`ui/widgets/shared/`) in the shared
  `ChartsEditor` (the Edit mode, Finances' too);
  `ProjectionsCard(scope)` lists the projections whose `stockId` matches
  the scope and opens `ProjectionFormScreen`.
- `models/stocks/earnings.dart`: `earningsBetween` (holdings, from, to) gives
  `Earnings`: `startValue`, `added` and `endValue`, what was `earned` (the
  end − the start − the money added), `averageInvested` and
  `earnedFraction` (earned ÷ it, money-weighted), and the investment's
  own, time-weighted `growth`. Yearly earnings use it per year;
  `periodEarningsProvider((scope, period))` per chart period (the line
  above Profit % over time, whose % on All is the chart's last point
  instead). Checked against hand-worked figures in
  `test/stocks/earnings_test.dart`.
- `models/stocks/projection_math.dart`: `ProjectionBase` (value, invested,
  amount-weighted average days held) gives each method's yearly rate;
  `project` returns a `ProjectionOutcome` (the rate and the target date's
  value, or why not); `projectionCurve` gives the chart's monthly points.
  Checked against the sheet's three methods in
  `test/stocks/projection_math_test.dart`.
- `models/stocks/yearly_earnings.dart`: `holdingYears` (one stock, its currency;
  null when a needed close is missing) and `portfolioYears` (€ at today's
  rates): a `YearEarnings` per year, with its `Earnings`, whether it's
  `complete`, and in the first year the day of the `firstBuy`.
- `models/stocks/chart_series.dart`: `valueSeries`, `priceWithBuys`,
  `profitPerBuy`, `allocation`, and `thin` (at most `maxChartPoints`).
- Date-dependent code reads `todayProvider`, never `LocalDate.today()`, so
  tests can fix the date. Only what's fetched (the price refresh, the
  search) and the "updated …" times use the device's clock directly.

### Backup

The file (`BackupFile`, version `schemaVersion`, now 5) holds the
database's stores that keep the user's data, each record as the database
keeps it (`BackupRecord`: key and value):

```json
{
  "app": "just_utilities",
  "version": 5,
  "exportedAt": "2026-11-28T10:42:00.000Z",
  "stores": {
    "stocks": [{"key": 1, "value": {"symbol": "VUAA.DE", "name": "…", "exchange": "XETRA", "currency": "EUR"}}],
    "purchases": [{"key": 1, "value": {"uuid": "…", "stockId": 1, "date": "2025-06-30", "amount": 100, "shares": 0.98775187}}],
    "charts": [{"key": "overview", "value": {"charts": [{"uuid": "…", "kind": "valueVsInvested", "period": "all"}]}}],
    "projections": [{"key": 1, "value": {"uuid": "…", "name": "…", "stockId": null, "targetDate": "2040-09-01", "method": "fixedRate", "fixedRate": 0.08, "monthly": 500}}],
    "balances": [{"key": 1, "value": {"uuid": "…", "month": "2026-05", "amount": 70000, "currency": "SEK", "otherSavings": 3000, "oneOff": false, "note": ""}}],
    "salaries": [{"key": 1, "value": {"uuid": "…", "month": "2026-05", "net": 32000, "gross": 44000, "currency": "SEK"}}],
    "financesCharts": [{"key": "savings", "value": {"charts": [{"uuid": "…", "kind": "savingsPerMonth", "period": "year1"}]}}],
    "financesSettings": [{"key": "settings", "value": {"currency": "SEK"}}],
    "companies": [{"key": 1, "value": {"uuid": "…", "name": "Acme", "currency": "EUR"}}],
    "projects": [{"key": 1, "value": {"uuid": "…", "companyId": 1, "name": "App", "start": "2026-02-01", "rate": 60, "fixedPrice": null, "archived": null}}],
    "hours": [{"key": 1, "value": {"uuid": "…", "projectId": 1, "date": "2026-02-03", "hours": 1.5, "task": "Sign-in screen"}}],
    "payments": [{"key": 1, "value": {"uuid": "…", "companyId": 1, "date": "2026-03-01", "amount": 3000, "projects": [{"projectId": 1, "amount": 3000}]}}],
    "projectsCharts": [{"key": "company:1", "value": {"charts": [{"uuid": "…", "kind": "paidPerMonth", "period": "all"}]}}],
    "projectsSettings": [{"key": "settings", "value": {"currency": "EUR"}}],
    "rents": [{"key": 1, "value": {"uuid": "…", "name": "Apartment", "currency": "SEK", "firstMonth": "2026-08", "lastMonth": null, "amount": 9000}}],
    "rentChanges": [{"key": 1, "value": {"uuid": "…", "rentId": 1, "month": "2026-10", "amount": 9500}}],
    "rentPayments": [{"key": 3, "value": {"uuid": "…", "rentId": 1, "date": "2026-09-29", "amount": 800, "currency": "EUR", "converted": 9000, "rate": 11.25, "rateDate": "2026-09-29"}}],
    "rentCharts": [{"key": "rent:1", "value": {"charts": [{"uuid": "…", "kind": "rentAndPaid", "period": "all"}]}}],
    "rentSettings": [{"key": "settings", "value": {"currency": "SEK"}}],
    "cars": [{"key": 1, "value": {"uuid": "…", "name": "Volvo V60", "plate": "KJL 47P", "bought": "2026-03-15", "cost": 289000, "currency": "SEK", "converted": 25287.5, "rate": 0.0875, "rateDate": "2026-03-13"}}],
    "carKm": [{"key": 1, "value": {"uuid": "…", "carId": 1, "month": "2026-03", "km": 600.5}}],
    "carTyres": [{"key": 1, "value": {"uuid": "…", "carId": 1, "kind": "winter", "name": "Nokian Hakkapeliitta R5", "dimension": "205/55 R16", "earlierKm": 8000}}],
    "carFittings": [{"key": 2, "value": {"uuid": "…", "carId": 1, "tyreId": 2, "date": "2026-04-15", "kmBefore": 500}}],
    "carsCharts": [{"key": "tyres:1", "value": {"charts": [{"uuid": "…", "kind": "kmPerTyreSet", "period": "all"}]}}],
    "carsSettings": [{"key": "settings", "value": {"currency": "SEK"}}]
  }
}
```

- Each utility's part is a `BackupSection` in `backupSectionsProvider`
  (`providers/shared/utilities_providers.dart`), keyed by its utility's id, which
  exports its stores and plans an import from the file's stores. Stocks
  is `StocksBackupSection`, whose pure-Dart side is
  `models/stocks/stocks_backup.dart` (`StocksBackup.storesOf` (export: the
  records from `StocksData`, through the models) / `fromStores` (reading,
  each item naming its stock by symbol), the store names,
  `StocksImport.plan`) and whose writes are `StocksRepository.data()` /
  `importBackup(plan)`. Finances is `FinancesBackupSection`
  (`models/finances/finances_backup.dart`: `FinancesBackup.storesOf` /
  `fromStores`, `FinancesImport.plan`; writes:
  `FinancesRepository.data()` / `importBackup(plan)`); a tab's charts are
  the record keyed by the tab, and `settings` is null until the chip is
  used. Projects is `ProjectsBackupSection` (`models/projects/projects_backup.dart`:
  `ProjectsBackup.storesOf` / `fromStores`, each project, line of hours,
  payment (the projects it belongs to too) and chart naming its company or
  project by uuid, `ProjectsImport.plan` with what it leaves out:
  `archivedLeftOut` (counts by the archived project's uuid); writes:
  `ProjectsRepository.data()` / `importBackup(plan)`, which maps the uuids
  to this device's ids and checks again what's archived here). Rent
  is `RentBackupSection` (`models/rent/rent_backup.dart`:
  `RentBackup.storesOf` / `fromStores`, each change, payment and chart
  naming its rent by uuid, `RentImport.plan` with what it leaves out:
  `changesLeftOut` (`ChangeLeftOut`), `otherCurrency` (by rent uuid);
  writes: `RentRepository.data()` / `importBackup(plan)`, which checks
  the months and currencies again). Cars is `CarsBackupSection`
  (`models/cars/cars_backup.dart`: `CarsBackup.storesOf` / `fromStores`,
  each month, set and chart naming its car by uuid and each fitting its
  car and set, `CarsImport.plan` with what it leaves out: `kmLeftOut` and
  `fittingsLeftOut` (`CarsLeftOut`); writes: `CarsRepository.data()` /
  `importBackup(plan)`, which checks the months, days and purchase dates
  again).
- `BackupActions.export` builds the file from every section's stores and
  hands it to `BackupFiles` (`backupFilesProvider`: share_plus, or
  file_picker's Save dialog on Linux). `pickImport` → `read(bytes)`
  decodes the file (`BackupException` for anything that can't be
  imported), brings an older one up to date with the database's
  migrations, and asks every section for its plan: a `PendingImport` (the
  parts by key, which is their utility's id) whose `adds` / `alreadyHere`
  / `leftOut` are the dialog's lines and whose `apply()` imports, returns
  "Imported …"'s parts, and puts on home (`onImported`) each utility whose
  part added something. `BackupCard` (Settings) runs it all.
- Versions: the file's `version` is the database's (`schemaVersion`);
  `decodeBackup` refuses a newer one (asking for an update) and one older
  than `firstBackupVersion` (3: older files were laid out per utility),
  and runs the migrations after the file's version on its stores
  (`migrateBackupStores`, on `MemoryStores`). The preferences have no
  version.
- A new utility that keeps data adds its section to
  `backupSectionsProvider` (keyed by its id) with the stores it backs up,
  its counts to `backupSummaryProvider`, and `summary` / `deleteData` to
  its `Utility`; changes to its stores' format are migrations in
  `services/migrations/`, which backups get too.

### Routing

`routerProvider` makes one `GoRouter` per ProviderScope. Every screen is a
route nested under `/` (`/add`, `/settings`, `/stocks`, …), so
`context.go(path)` builds the pages above it: back (Android button,
browser, app bar arrow) leads up the path, and a web URL opened directly
gives the same stack. A utility's routes redirect to `/` while it isn't on
home (`redirect` reads `homeUtilitiesProvider`). Unknown paths show
`NotFoundScreen` with "Go home". A new utility adds its
`GoRoute` (nested under `/`) in `services/routing/app_routes.dart` and a
`Utility` entry in `providers/shared/utilities_providers.dart` (and its backup
part: see Backup).

### Theme

`buildAppTheme(brightness)` starts from `ColorScheme.fromSeed(indigo)` and
overrides the roles from the approved palette (light and dark values in
`_colorScheme`). Amber is the `tertiary` role. `FinanceColors`
(`FinanceColors.of(context)`, `forValue(x)`) holds gain/loss colors, which
the scheme has no role for. Take colors from the theme, not `Colors.*`.

### App icon (`tool/app_icon`)

`generate_app_icon_test.dart` draws the toolbox on a 120-unit tile and
writes `assets/icon/`: `icon.png` (rounded tile: Android before adaptive
icons, Windows), `icon_web.png` (full-bleed square with the toolbox inside
the maskable safe circle, since flutter_launcher_icons makes the web's
maskable icons from the same image), `icon_ios.png` (full-bleed square),
`icon_ios_dark.png`
and `icon_ios_tinted.png` (iOS 18 variants), `icon_macos.png` (tile inside
Apple's 824/1024 margins), `icon_foreground.png` and `icon_monochrome.png`
(Android adaptive layers on the 108 dp canvas, the toolbox inside the 66 dp
safe circle, `adaptive_icon_foreground_inset: 0`). It also writes the Linux
window icon `linux/runner/resources/app_icon.png`, which
`linux/CMakeLists.txt` installs into the bundle's `data/` and
`my_application.cc` loads. Everything flutter_launcher_icons writes
(mipmaps, `colors.xml`, `AppIcon.appiconset`, `web/icons`, `favicon.png`,
`app_icon.ico`, macOS icons) is generated: change the generator, not the
files.

## Conventions

- Lints: `analysis_options.yaml` (strict casts/inference/raw types, single
  quotes, final locals, ordered directives, constructors first).
- Immutable models with `copyWith`, `toJson`/`fromJson`; one concept per
  file. **Everything saved or parsed goes through a model**: database
  records, backup files and the web APIs' answers (`fromJson` / `toJson`,
  `listFromJson` / `listToJson` for a record holding a list);
  repositories and services never read or build JSON fields themselves.
  Calculations get unit tests.
- **Every format change is a migration** in a file of its own in
  `lib/src/services/migrations/` (one for the database and backups, which
  share the format), named after its version, whose comment says exactly
  what it changes; it works on raw records (through `DatabaseSession`),
  not models, and is tested on a database and on a backup's stores saved
  at the version before it.
- Widget tests start the real app with `test/support/test_app.dart`
  (`pumpApp`: in-memory preferences and database filled by `seed`, Yahoo
  and the ECB rates on given clients — by default one that fails the test
  if called —, `location` to open; `appContainer` gives the app's
  ProviderContainer). `FakeYahoo` answers searches and charts;
  `seedVuaa()` (`test/support/stocks_seed.dart`) stores VUAA with the
  sheet's purchases, a price (129.28) and two closes (2025-12-30,
  2026-11-28). A seeded stock is refreshed at start, so give such tests a
  `FakeYahoo`.
- `test/support/finances_seed.dart` has made-up balances and salaries
  (Nov 2025 – May 2026 in SEK, a one-off in February, no balance in
  April, no salary in April, no other savings; `balance(…, otherSavings:)`
  makes some); the user's own Finances figures stay out of the
  repository.
- `test/support/projects_seed.dart` has made-up companies (Acme in EUR:
  a fixed-price project, two hourly ones, a payment of €3,000 for the
  first and one of €1,500 for the first two, €510 owed;
  Nordic AB in SEK: one hourly project, 2,000 kr owed) and builders
  (`company`, `hourly`, `fixed`, `hours`, `payment(…, parts: {3: 140})`
  with its projects by id; without `parts` it waits for a project); the
  user's own Projects figures stay out of the repository.
- `test/support/rent_seed.dart` has made-up rents (Apartment in SEK from
  Aug 2026, 9,000 kr then 9,500 kr from Oct, a payment of 800 € saved as
  9,000 kr at 11.25, 10,000 kr unpaid on 28 Nov 2026; Studio in EUR, Sep
  2026 – Feb 2027, 400 € paid ahead) and builders (`rent`, `rentChange`,
  `rentPayment`).
- `test/support/cars_seed.dart` has made-up cars (a Volvo bought 15 Mar
  2026 for 289,000 kr, 12,100 km Mar – Nov 2026, winter tyres with 8,000
  km before, summer ones from 15 Apr and winter again from 28 Oct, with
  km before both swaps: winter 11,000 km, summer 9,100 km; a Toyota bought
  in 2021 for 12,500 € with all-year tyres) and builders (`car`, `carKm`,
  `tyreSet`, `fitting`).
- `test/support/sheet_data.dart` has the user's 18 VUAA purchases;
  `test/support/fake_yahoo.dart` builds Yahoo-shaped chart responses and a
  recording `MockClient`; `test/stocks/fixtures/` has two real Yahoo
  responses (VUAA.DE, NVIDIA's split).
- Never reach the network in tests; check real endpoints with a temporary
  test (`*_tmp_test.dart`) and delete it.
- Code comments describe this project on its own terms (no references to
  other projects).
