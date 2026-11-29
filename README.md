# Just Utilities

Everyday utilities in one Flutter app, for Android, iOS, web, Windows, macOS
and Linux.

The home screen starts empty, with only an **Add** tile: it opens a list of
every utility, where you tick the ones you use and add them (those already
on home are greyed out). Each tile opens its utility full screen, and back
leads home. A tile's ⋮ menu moves it left or right, or removes it from home,
which deletes everything that utility keeps on the device (it asks first;
export a backup before if you want to keep it). Settings has the theme
(System, Light or Dark) and the backup.

## Utilities

### Stocks

Tracks stock purchases and how they're doing, per stock and overall:

- add stocks, ETFs and funds by searching Yahoo Finance (each result shows
  its price and currency; one tap adds it),
- add each purchase (date, amount and shares, as your broker shows them;
  the price per share is calculated), and edit or delete it from its ⋮ menu,
- current prices from Yahoo Finance, fetched at every app start and with a
  refresh button,
- each stock in its own currency, the overall in € (ECB rates, today's rate),
- stock splits handled automatically,
- value, invested, profit and today's change, per stock and overall, and each
  purchase's profit,
- projections to a target date, for the overall or one stock (from your
  return, or a fixed yearly rate you choose, with optional monthly
  contributions),
- charts you pick, arrange and give a period, on the overview and on each
  stock: value vs invested, profit % over time (with what the period
  earned, in money and as the investment's own return), price with your
  buys, profit per buy, yearly earnings, allocation, projections,
- what you earned in each calendar year, per stock and overall, with the
  investment's own return in it (time-weighted, as funds report a year: for
  one stock, its price change over the year, or from your first buy),
- backup export/import to move data between devices (see [Backup](#backup)).

The overview shows every stock together and each stock, with its charts and
projections; each stock's page has its own charts, projections and
purchases. A screen starts with no charts and no projections: **Add chart**
and **Add projection** stand in their place until you add one. Prices
refresh at every start, with the refresh button or by pulling down. Tap
Edit above the charts to add, remove or reorder them.
Numbers are written the way the device's region writes them; dates in
English.

### Finances

Month by month: what's in the bank at the end of each month, and the
salary.

- **Savings** tab: add your balance at the end of each month (one a
  month); what changed since the balance before is what the month saved. A
  month can be marked a **one-off** (with an optional note, like buying a
  flat): it's left out of the savings figures (savings per month and per
  year, averages, the share of net pay), while the balance line keeps it.
  The card shows the latest balance and what its month added, this year's
  savings (a month on average, and as a share of net pay), and a month on
  average since the first balance.
- **Salary** tab: add each month's net and gross pay (one a month); the tax
  is gross − net. The card shows the latest month, this year and everything
  since the first salary; a total's tax % is its tax over its gross.
- Every amount is in **SEK or EUR**, picked in its form (the last one used
  comes first). The chip on the app bar sets the currency of the totals,
  changes and charts; amounts in the other currency are converted at
  today's ECB rate, fetched when needed. The lists show each amount as it
  was typed.
- Charts you pick, arrange and give a period, on each tab: balance over
  time, savings per month, savings per year, share of net pay saved; salary
  over time (net and gross), tax % over time, salary per year. Like in
  Stocks, a tab starts with none: **Add chart** stands in their place.
- Edit or delete a balance or salary from its ⋮ menu.

## Backup

Settings → Backup has two rows:

- **Export backup** shares one JSON file with everything
  (`just_utilities_backup_<date>.json`): Stocks' stocks, purchases, charts
  and projections, and Finances' balances, salaries, charts and currency of
  the totals. It opens the share sheet (Drive, mail, Quick Share or
  AirDrop, Files, …); Linux, whose share sheet can't take files, opens a
  Save dialog, and a browser that can't share files downloads it. Prices
  aren't in the file: they're fetched again.
- **Import backup** picks such a file and, before changing anything, says
  what it will add. It adds every purchase, chart, projection, balance and
  salary whose id this device doesn't have (stocks are matched by their
  symbol) and never removes or changes anything here: something edited
  here keeps its edit, and something deleted here comes back if the backup
  still has it. A chart is left out when its screen or tab already shows
  that kind, and a balance or salary when this device has another one for
  its month. The backup's currency of the totals is taken only when this
  device hasn't picked one. A utility the import adds something to is put
  on home.

Backup files and the database each carry a format version: backups are at
1, the database at 2 (which added the home list; a database from before it
puts on home every utility that has data). When a format changes, its
version goes up and the app migrates the older ones; an app older than a
backup refuses it and asks to be updated. Each change is a migration in a
file of its own that says what it changes:
`lib/src/services/database/migrations/` for the database
(`v002_home_list.dart` so far) and `lib/src/services/backup/migrations/` for
backup files (none yet). The
preferences keep only the theme, so they have no version.

## Getting started

Requires Flutter 3.50 or newer (Dart 3.14).

```bash
flutter pub get
flutter run -d chrome      # or: windows, macos, linux, an Android/iOS device
flutter test
```

Data is stored on each device (sembast: a file in the app support directory,
IndexedDB on web), the home list and the latest ECB rates included; only the
theme is kept with shared_preferences.

### Android release APKs

```bash
flutter build apk --release --split-per-abi
```

This writes one APK per processor type to `build/app/outputs/flutter-apk/`:
`app-arm64-v8a-release.apk` for almost every current phone and tablet,
`app-armeabi-v7a-release.apk` for older 32-bit devices, and
`app-x86_64-release.apk` for emulators and the odd x86 tablet. They're
signed with the debug key for now: fine to install yourself, but not for
Google Play, and an APK signed with a real release key won't install over
them later (uninstall first; export a backup before that).

On web, the app reaches Yahoo Finance through its own origin at `/yahoo/`
(browsers block Yahoo's responses, which have no CORS headers).
`flutter run -d chrome` already forwards that path, through
`web_dev_config.yaml`; a hosted web build needs the rule below.

## Web hosting

The web server has two jobs:

- serve `index.html` for paths that aren't files, as the web build uses path
  URLs (`/stocks` rather than `/#/stocks`);
- forward `/yahoo/` to Yahoo Finance, on the same origin, so the Stocks
  prices load in the browser. Only the two endpoints the app uses are
  forwarded, and no cookies go either way.

With nginx:

```nginx
server {
    # ...
    root /var/www/just_utilities;   # the contents of build/web

    location / {
        try_files $uri $uri/ /index.html;
    }

    # Yahoo Finance for the Stocks utility.
    location ~ ^/yahoo/(v8/finance/chart/|v1/finance/search) {
        rewrite ^/yahoo/(.*)$ /$1 break;
        proxy_pass https://query1.finance.yahoo.com;
        proxy_ssl_server_name on;
        proxy_set_header Host query1.finance.yahoo.com;
        proxy_set_header Cookie "";
        proxy_hide_header Set-Cookie;
    }
}
```

Build with `flutter build web` and copy `build/web/` to the server. If the app
is served from a sub-path, build with `--base-href /sub/path/` and
`--dart-define=YAHOO_URL=/sub/path/yahoo`, and put the sub-path in the
`/yahoo/` location too.

## App icon

The icon (a toolbox with a rising chart line) is drawn by code. To change it,
edit `tool/app_icon/generate_app_icon_test.dart`, then:

```bash
flutter test tool/app_icon/generate_app_icon_test.dart   # draws assets/icon/
dart run flutter_launcher_icons                          # all platform icons
```

The generator also writes the Linux window icon
(`linux/runner/resources/app_icon.png`), which flutter_launcher_icons doesn't
cover.

## Project layout

```text
lib/main.dart                    start-up
lib/src/app.dart                 MaterialApp, theme, router
lib/src/models/                  every model (what's saved or parsed)
lib/src/repositories/            every repository (reads and writes data)
lib/src/providers/               every Riverpod provider, notifier and
                                 action class
lib/src/services/database/       the database: the only folder that knows
                                 which engine it is (sembast), and its
                                 migrations
lib/src/services/backup/         backup files: format, migrations, sharing
lib/src/services/prices/         Yahoo Finance and the ECB rates (Stocks'
                                 overall, Finances' totals)
lib/src/services/routing/        go_router routes
lib/src/ui/screens/              every screen
lib/src/ui/widgets/shared/       widgets used by more than one screen
lib/src/ui/widgets/<screen>/     one screen's own widgets
lib/src/ui/theme/                colors and component styles
lib/src/utils/                   small helpers (formats, ids, text)
test/                            tests
tool/app_icon/                   icon generator
web_dev_config.yaml              dev server proxy for /yahoo/
```
