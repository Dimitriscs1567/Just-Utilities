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
  Work in the steps under [Status](#status). When a step is done, stop and
  tell the user what changed and how it was verified, so they can commit;
  continue only when they say so.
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

## Tech stack and API gotchas

Versions resolved on 2026-11-28 (Flutter 3.50.1, Dart 3.14.0):

| Package | Version | Notes |
| --- | --- | --- |
| material_ui | 1.11 | **Import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`.** Material moved out of the framework in Flutter 3.47; go_router already uses `material_ui`, and mixing both gives two different `ThemeData` types. Theme classes are the `…ThemeData` ones (`CardThemeData`, `InputDecorationThemeData`). |
| flutter_riverpod | 3.5 | No code generation. `Notifier`/`NotifierProvider`; values loaded before `runApp` are provided with `overrideWithValue`. **Providers nobody listens to are paused**, and `container.read(p.future)` doesn't listen, so a stream provider read that way never gets a value: listen first (see `value()` in `test/stocks/price_refresh_test.dart`). Less common types (`ProviderListenable`) come from `package:flutter_riverpod/misc.dart`. `ref.mounted` after awaits in notifiers. |
| go_router | 18.1 | Every screen is nested under `/` (see Routing). |
| shared_preferences | 2.5 | `SharedPreferencesWithCache` with an allow-list of keys. Tests use `InMemorySharedPreferencesAsync` from `shared_preferences_platform_interface` (dev dependency). |
| sembast / sembast_web | 3.10 / 2.4 | `sembast_io` on native, `sembast_web` (IndexedDB) on web, picked by a conditional import on `dart.library.js_interop` (`core/database/`). Tests use `newDatabaseFactoryMemory()`. A deleted int key can be handed to the next new record, so delete dependent records in the same transaction. |
| path_provider, path | 2.1 / 1.9 | The database file is in the app support directory. |
| http | 1.6 | Yahoo Finance and Frankfurter. Tests use `MockClient` (`test/support/fake_yahoo.dart`). |
| flutter_launcher_icons | 0.14.4 | Dev dependency; config in `flutter_launcher_icons.yaml`. Doesn't do Linux (see App icon). |
| flutter_web_plugins | SDK | `usePathUrlStrategy()`; a no-op on other platforms. |

`flutter test` builds the asset bundle first, so every asset declared in
`pubspec.yaml` must exist; that's why the Linux window icon isn't a Flutter
asset (the icon generator, a test, would fail before drawing it).

`flutter test --platform chrome` doesn't work on this machine: every suite,
even a trivial one, stalls while loading ("stalled CanvasKit WASM fetch").
Check web behavior in the running app (browser pane) instead.

Yahoo Finance (`services/yahoo_finance.dart`):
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
- Theme: **indigo `#4F46E5` with amber `#D97706` accents** (palette 2 of
  three), light and dark; gains green, losses red. **No** wallpaper colors
  (Material You): always the palette.
- App icon: a white **toolbox** with an amber latch and an indigo rising
  chart line on an indigo `#4338CA` rounded tile (concept B of six).
- Data stays on each device (sembast); preferences in shared_preferences.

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
- **Charts**: on the overview and on each stock the user adds, removes and
  reorders charts picked from a list — value vs invested over time, profit %
  over time, price with your buys, profit per buy (as in the sheet: each
  purchase's profit % and the total), yearly earnings, projections,
  allocation — each with its own period. Defaults: overview = value vs
  invested and yearly earnings; each stock = profit per buy.
- Data entry: the user **types the purchases in** (no Excel import).
- **Backup export/import** (a JSON file) to move data between devices or
  after a reinstall.
- The confirmed screens (mockup, 2026-11-28): overview (overall card, stock
  list, charts, projections, "Add chart" / "Add projection"), stock detail
  (price and change today, value / profit / invested / shares, charts,
  purchases with their profit %, "Add purchase"), add purchase (date,
  amount, shares; shows the calculated price — the mockup had price and
  calculated shares, before the change above), add projection (name, for,
  target date, growth method with a typed rate for the fixed one, monthly
  contribution, live result).

**Open points** (ask when the step gets there)
- Step 4: whether a saved year changes when a purchase from that year is
  added or edited later; how monthly contributions are timed; which rate
  converts a non-€ stock's saved yearly earnings (the year-end rate or
  today's).
- Step 5: whether importing a backup replaces or merges the data.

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

## Architecture

```text
lib/
  main.dart             path URLs, loads preferences and opens the
                        database (together), ProviderScope
  src/
    app.dart            MaterialApp.router: themes, theme mode, router;
                        listens to the utilities' startupProviders
    core/               preferences.dart: AppPreferences
                        (SharedPreferencesWithCache), themeModeProvider;
                        local_date.dart: LocalDate; database/: the sembast
                        database (io / web opener), databaseProvider
    routing/            app_router.dart: routerProvider (GoRouter)
    theme/              app_theme.dart: buildAppTheme, AppPalette,
                        FinanceColors (gain / loss ThemeExtension)
    ui/                 home_screen (launcher grid), settings_screen,
                        not_found_screen
    utilities/
      utility.dart      Utility (name, icon, path), the `utilities` list
                        shown on home, startupProviders
      stocks/
        domain/         Stock, Purchase, Quote, Split, PriceHistory,
                        FxRates + toEuro, holdings.dart (adjustedShares,
                        PurchaseResult, StockHolding, Portfolio)   pure Dart
        data/           StocksRepository (user data), PriceCache (fetched)
        services/       YahooFinance (search, chart), Frankfurter (rates)
        state/          providers.dart, price_refresh.dart (PriceRefresher)
        stocks_routes.dart, ui/ (screens)
tool/app_icon/          icon generator (a test, so dart:ui can draw)
assets/icon/            icon sources (generated; inputs of
                        flutter_launcher_icons)
web_dev_config.yaml     dev server proxy for /yahoo/
```

### Stocks data (sembast)

One database, `just_utilities.db` (app support directory; IndexedDB on
web), schema version 1. The stored JSON is the on-device format; changing it
needs a migration (`onVersionChanged`).

- `stocks` (int key): `{symbol, name, exchange, currency}`.
- `purchases` (int key): `{stockId, date: 'yyyy-MM-dd', amount, shares}`;
  the price is never stored (amount ÷ shares). Sorted by date, then key.
  `deleteStock` deletes the stock's purchases in the same transaction.
- `quotes` (symbol key): `{symbol, currency, price, previousClose,
  marketTime, fetchedAt}`, times as epoch ms (UTC).
- `priceHistory` (symbol key): `{currency, from, closes: {'yyyy-MM-dd':
  close}}` (split-adjusted closes).
- `splits` (symbol key): `{splits: [{date, numerator, denominator}]}`.
- `fxRates` (key `latest`): `{date, perEuro: {code: rate}, fetchedAt}`.

`StocksRepository` holds the user's data (what a backup will export);
`PriceCache` holds what refreshes fetched (`savePrices` writes a symbol's
quote, history and splits in one transaction; `forget(symbol)` drops them).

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
and `priceHistoryProvider(symbol)` (sembast streams), and the derived
`holdingsProvider` / `portfolioProvider`.

### Holdings (`domain/holdings.dart`)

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

### Routing

`routerProvider` makes one `GoRouter` per ProviderScope. Every screen is a
route nested under `/` (`/settings`, `/stocks`, …), so `context.go(path)`
builds the pages above it: back (Android button, browser, app bar arrow)
leads up the path, and a web URL opened directly gives the same stack.
Unknown paths show `NotFoundScreen` with "Go home". A new utility adds its
`GoRoute` (nested under `/`) in `app_router.dart` and a `Utility` entry in
`utility.dart`.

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
  file. Calculations get unit tests.
- Widget tests start the real app with `test/support/test_app.dart`
  (`pumpApp`: in-memory preferences and database, Yahoo and the ECB rates
  on a client that fails the test if called; `appContainer` gives the app's
  ProviderContainer, e.g. to `go` somewhere).
- `test/support/sheet_data.dart` has the user's 18 VUAA purchases;
  `test/support/fake_yahoo.dart` builds Yahoo-shaped chart responses and a
  recording `MockClient`; `test/stocks/fixtures/` has two real Yahoo
  responses (VUAA.DE, NVIDIA's split).
- Never reach the network in tests; check real endpoints with a temporary
  test (`*_tmp_test.dart`) and delete it.
- Code comments describe this project on its own terms (no references to
  other projects).

## Status

- [x] **Step 1 — Scaffold, theme, icon** (2026-11-28): Flutter project for
  all six platforms, git, latest dependencies, strict lints, app name on
  every platform, indigo/amber theme (light + dark) with gain/loss colors,
  theme mode setting, go_router shell (launcher grid, settings, not found,
  Stocks route), toolbox app icon for every platform, README/CLAUDE.md;
  7 tests.
- [x] **Step 2 — Data and prices** (2026-11-28): models, sembast (io +
  web), stocks repository and price cache, Yahoo Finance client (search,
  chart with splits), ECB rates, the price refresh at every start (and on
  demand), split-adjusted holdings and the overall in €, the `/yahoo/`
  proxy for web (dev server + nginx in README); 48 tests. Checked live:
  VUAA.DE (365 closes since 2025-06-23), NVIDIA's split, Barclays in pence,
  search, ECB rates, the dev server proxy from the browser.
- [ ] **Step 3 — Stocks screens**: overview, stock detail, add stock, add /
  edit / delete purchases, refresh.
- [ ] **Step 4 — Charts, projections, yearly earnings.**
- [ ] **Step 5 — Backup export/import**, final checks on every platform
  that builds here.
