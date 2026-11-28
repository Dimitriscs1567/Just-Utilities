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
| material_ui | 1.11 | **Import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`.** Material moved out of the framework in Flutter 3.47; go_router already uses `material_ui`, and mixing both gives two different `ThemeData` types. Theme classes are the `…ThemeData` ones (`CardThemeData`, `InputDecorationThemeData`). Current APIs: radio tiles go inside a `RadioGroup` (their own `groupValue`/`onChanged` are deprecated), `DropdownButtonFormField(initialValue:)`, and `ReorderableListView(onReorderItem:)`, whose target index already allows for the moved item (`onReorder` is deprecated). |
| flutter_riverpod | 3.5 | No code generation. `Notifier`/`NotifierProvider`; values loaded before `runApp` are provided with `overrideWithValue`. **Providers nobody listens to are paused**, and `container.read(p.future)` doesn't listen, so a stream provider read that way never gets a value: listen first (see `value()` in `test/stocks/price_refresh_test.dart`). Less common types (`ProviderListenable`) come from `package:flutter_riverpod/misc.dart`. `ref.mounted` after awaits in notifiers. A `Provider` notifies only when its new value `!=` the old one, so `ref.invalidateSelf()` / `ref.invalidate` are cheap when nothing changed. Family keys need value equality (`ChartScope` overrides `==`; records have it). |
| go_router | 18.1 | Every screen is nested under `/` (see Routing). |
| shared_preferences | 2.5 | `SharedPreferencesWithCache` with an allow-list of keys. Tests use `InMemorySharedPreferencesAsync` from `shared_preferences_platform_interface` (dev dependency). |
| sembast / sembast_web | 3.10 / 2.4 | `sembast_io` on native, `sembast_web` (IndexedDB) on web, picked by a conditional import on `dart.library.js_interop` (`core/database/`). Tests use `newDatabaseFactoryMemory()`. A deleted int key can be handed to the next new record, so delete dependent records in the same transaction. |
| path_provider, path | 2.1 / 1.9 | The database file is in the app support directory. |
| http | 1.6 | Yahoo Finance and Frankfurter. Tests use `MockClient` (`test/support/fake_yahoo.dart`). |
| intl | 0.20 | Numbers in the device region's format (`NumberFormat.simpleCurrency`, percent, decimal with `turnOffGrouping` for form fields), dates with `'en_US'` (built in, needs no `initializeDateFormatting`). el_GR / sv_SE separate with U+00A0, not a space. |
| fl_chart | 1.3 | `LineChart` for every chart over dates (`ui/charts/date_line_chart.dart`), `PieChart` for allocation. It imports `package:flutter/material.dart` only in its candlestick chart, which the app doesn't use. `SideTitles(minIncluded: false, maxIncluded: false)` drops the labels at the axis ends, which crowd the regular ones. |
| flutter_launcher_icons | 0.14.4 | Dev dependency; config in `flutter_launcher_icons.yaml`. Doesn't do Linux (see App icon). |
| flutter_web_plugins | SDK | `usePathUrlStrategy()`; a no-op on other platforms. |

`flutter test` builds the asset bundle first, so every asset declared in
`pubspec.yaml` must exist; that's why the Linux window icon isn't a Flutter
asset (the icon generator, a test, would fail before drawing it).

`flutter test --platform chrome` doesn't work on this machine: every suite,
even a trivial one, stalls while loading ("stalled CanvasKit WASM fetch").
Check web behavior in the running app (browser pane) instead. There, the
debug build's engine asserts "ViewInsets cannot be negative" in the console
when the pane's viewport emulation resizes the page; it's the engine's own
debug check, not the app's, and it can swallow the next tap.

Widget test gotchas:
- `enterText` doesn't pump: pump before anything that depends on the
  rebuild (the purchase form's `PopScope.canPop`).
- A `Text.rich` is found with `find.textContaining(…, findRichText: true)`.
- sembast's `Finder` clashes with flutter_test's: import sembast with
  `show Database`.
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
  - A purchase added, edited or deleted later in a saved year **recalculates**
    that year and the years after it (they start from its end value); the
    saved year-end prices stay, so only purchase changes move a year.
  - Each stock's figure is in its own currency; the overall converts a
    non-€ stock's year at **today's rate**, like the overall itself, so the
    years add up to the overall profit (and move a little with the rate).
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
  allocation — each with its own period. Defaults: overview = value vs
  invested and yearly earnings; each stock = profit per buy.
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

**Open points** (ask when the step gets there)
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
- A stock is titled by its ticker (the symbol without its exchange suffix:
  VUAA for VUAA.DE); its card keeps exchange and currency visible and
  shortens a long name.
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
                        local_date.dart: LocalDate; today.dart:
                        todayProvider, clockProvider; database/: the
                        sembast database (io / web opener),
                        databaseProvider; formatting.dart: Formats,
                        formatsProvider, numberLocaleProvider, parseDecimal
    routing/            app_router.dart: routerProvider (GoRouter)
    theme/              app_theme.dart: buildAppTheme, AppPalette,
                        FinanceColors (gain / loss ThemeExtension)
    ui/                 home_screen (launcher grid), settings_screen,
                        not_found_screen; components/: CenteredListView,
                        EmptyState, confirmDelete / confirmDiscard
    utilities/
      utility.dart      Utility (name, icon, path), the `utilities` list
                        shown on home, startupProviders
      stocks/
        domain/         pure Dart: Stock, Purchase, Quote, Split,
                        PriceHistory, FxRates + toEuro, holdings.dart
                        (adjustedShares, PurchaseResult, StockHolding,
                        Portfolio), Projection + GrowthMethod,
                        projection_math.dart, yearly_earnings.dart,
                        chart_spec.dart (ChartScope, ChartKind,
                        ChartPeriod, ChartSpec), chart_series.dart
        data/           StocksRepository (user data), PriceCache (fetched)
        services/       YahooFinance (search, chart), Frankfurter (rates)
        state/          providers.dart, price_refresh.dart (PriceRefresher),
                        stock_actions.dart (StockActions)
        ui/             stocks_screen (overview), stock_screen (detail),
                        add_stock_screen, purchase_form_screen,
                        projection_form_screen; widgets/: RefreshStatus +
                        ProblemBanner, OverallCard, StockCard, PurchaseRow,
                        ChartsSection, ProjectionsCard; charts/:
                        DateLineChart (+ ChartLegend, ChartMessage) and the
                        chart widgets (value, purchase, yearly earnings,
                        allocation, projections)
        stocks_routes.dart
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
  `deleteStock` deletes the stock's purchases, projections and chart list
  in the same transaction.
- `charts` (string key `overview` or `stock:<id>`): `{charts: [{kind,
  period}]}` (`ChartKind` / `ChartPeriod` names), a screen's charts in
  order. No record means `defaultCharts(scope)`; a kind this version
  doesn't know is skipped.
- `projections` (int key): `{name, stockId (null: the overall),
  targetDate, method: 'holdingTime' | 'totalReturn' | 'fixedRate',
  fixedRate (a fraction: 0.08 is 8 %), monthly}`.
- `quotes` (symbol key): `{symbol, currency, price, previousClose,
  marketTime, fetchedAt}`, times as epoch ms (UTC).
- `priceHistory` (symbol key): `{currency, from, closes: {'yyyy-MM-dd':
  close}}` (split-adjusted closes).
- `splits` (symbol key): `{splits: [{date, numerator, denominator}]}`.
- `fxRates` (key `latest`): `{date, perEuro: {code: rate}, fetchedAt}`.

`StocksRepository` holds the user's data: stocks, purchases, charts and
projections (what a backup will export);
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

### Charts, projections, yearly earnings

- A `ChartScope` (the overview, or a stock by id) keys what a screen shows
  under its cards: `chartSpecsProvider(scope)` (its charts),
  `projectionBaseProvider(scope)`, `yearlyEarningsProvider(scope)` and
  `valueSeriesProvider((scope, period))`. The overview's figures are in €
  (the stocks the overall counts, at today's rates), a stock's in its
  currency.
- `ChartsSection(scope, currency, holding)` builds each `ChartKind`'s
  widget (`ui/charts/`) and has the Edit mode; `ProjectionsCard(scope)`
  lists the projections whose `stockId` matches the scope and opens
  `ProjectionFormScreen`.
- `domain/projection_math.dart`: `ProjectionBase` (value, invested,
  amount-weighted average days held) gives each method's yearly rate;
  `project` returns a `ProjectionOutcome` (the rate and the target date's
  value, or why not); `projectionCurve` gives the chart's monthly points.
  Checked against the sheet's three methods in
  `test/stocks/projection_math_test.dart`.
- `domain/yearly_earnings.dart`: `holdingYears` (one stock, its currency;
  null when a needed close is missing) and `portfolioYears` (€ at today's
  rates).
- `domain/chart_series.dart`: `valueSeries`, `priceWithBuys`,
  `profitPerBuy`, `allocation`, and `thin` (at most `maxChartPoints`).
- Date-dependent code reads `todayProvider`, never `LocalDate.today()`, so
  tests can fix the date. Only what's fetched (the price refresh, the
  search) and the "updated …" times use the device's clock directly.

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
  (`pumpApp`: in-memory preferences and database filled by `seed`, Yahoo
  and the ECB rates on given clients — by default one that fails the test
  if called —, `location` to open; `appContainer` gives the app's
  ProviderContainer). `FakeYahoo` answers searches and charts;
  `seedVuaa()` (`test/support/stocks_seed.dart`) stores VUAA with the
  sheet's purchases, a price (129.28) and two closes (2025-12-30,
  2026-11-28). A seeded stock is refreshed at start, so give such tests a
  `FakeYahoo`.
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
- [x] **Step 3 — Stocks screens** (2026-11-28): overview (refresh status
  and failure banner, overall card, stock cards, empty state, refresh
  button and pull-down), add stock (search with prices, one tap adds),
  stock page (price and change, value / profit / invested / shares,
  purchases with ⋮ Edit / Delete, Delete stock), purchase form (date,
  amount, shares, calculated price, discard guard), region number formats;
  66 tests. Checked on web in the browser pane with real Yahoo data through
  the dev proxy: search, add, purchase with commas and the date picker,
  row menu, delete confirmations, overview, dark mode, a reload restoring
  the data from IndexedDB.
- [x] **Step 4 — Charts, projections, yearly earnings** (2026-11-28):
  charts on the overview and on each stock (seven kinds; Edit mode to add,
  remove and reorder; a period each; values on touch or hover),
  projections (three growth methods, monthly contributions, live result,
  overall or per stock, ⋮ Edit / Delete), yearly earnings per stock and
  overall, today's date moving on by itself; 89 tests. Checked on web in
  the browser pane with real Yahoo history: value vs invested and its
  tooltip, yearly earnings, allocation, the projections chart and form,
  Edit mode, profit per buy and price with your buys on a stock's page.
  Built: web, Windows, Android debug APK.
- [ ] **Step 5 — Backup export/import**, final checks on every platform
  that builds here.
