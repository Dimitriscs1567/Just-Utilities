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
  earned, in money and as a % of what you had invested on average in it),
  price with your buys, profit per buy, yearly earnings, allocation,
  projections,
- what you earned in each calendar year, per stock and overall, in money
  and as a % of what you had invested on average that year (each purchase
  counts from its own day on). Tap a year to see how it comes about: what
  it was worth at the start, the money you added, what it was worth at the
  end, and how the stock itself did (its price change over the year, or
  from your first buy),
- backup export/import to move data between devices (see [Backup](#backup)).

The overview shows every stock together and each stock (its card has the
current price after the ticker), with its charts and projections; each
stock's page has its own charts, projections and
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
  month), and optionally its **other savings**: money saved elsewhere (a
  fund, a pension) that isn't in the balance. What a month saved is its
  balance's change since the balance before plus its other savings; the
  balance line shows only the balances. A month can be marked a
  **one-off** (with an optional note, like buying a flat): it's left out of
  the savings figures (savings per month and per year, averages, the share
  of net pay), other savings included, while the balance line keeps it.
  The card shows the latest balance and what its month saved (naming the
  part saved elsewhere), this year's savings (a month on average, and as a
  share of net pay), and a month on average since the first balance; a
  balance's row names its other savings too.
- **Salary** tab: add each month's net and gross pay (one a month); the tax
  is gross − net. The card shows the latest month, this year and everything
  since the first salary; a total's tax % is its tax over its gross.
- A salary is paid at the end of its month, so it counts in the **next
  month's savings**: July's share of net pay is July's savings over June's
  net pay, and a year's share takes January's savings with December's pay.
- Every amount is in **SEK or EUR**, picked in its form (the last one used
  comes first). The chip on the app bar sets the currency of the totals,
  changes and charts; amounts in the other currency are converted at
  today's ECB rate, fetched when needed. The lists of balances and
  salaries are in that currency too (as typed until the rate is there);
  the forms keep each amount as it was typed.
- Charts you pick, arrange and give a period, on each tab: balance over
  time, savings per month, savings per year, share of net pay saved; salary
  over time (net and gross), tax % over time, salary per year. Like in
  Stocks, a tab starts with none: **Add chart** stands in their place.
- Edit or delete a balance or salary from its ⋮ menu.

### Projects

The work you do for other companies: each **company**, its **projects**,
the **hours** you work on them and the **payments** the company makes.

- A company has one currency, **EUR or SEK**: its projects' rates and
  prices and its payments are all typed and saved in it (changing it in
  Edit company relabels them; nothing is converted).
- The **chip in the app bar** ("EUR ▾"), on the overview and on every
  company's and project's page, picks the currency Projects **shows** all
  its amounts in: totals, companies, projects, hours, payments and charts.
  What's in the other currency is converted at today's ECB rate, in whole
  kronor or euros (as typed until the rate is there). The forms stay in
  the company's currency.
- A project is billed **by the hour** (its price is its hours × its rate)
  or at a **fixed price** (its hours are still logged, without changing
  the price). It has a **start date**.
- Log hours with their date, the hours (1.5 for an hour and a half) and
  what you worked on; the form shows what they cost.
- Every **payment belongs to projects** of its company. By itself it goes
  to the oldest that still owe (by start date), each up to what it owes;
  the form shows which ones it reaches and what each gets, and you can tick
  others, in the order it should pay them. Money beyond everything owed is
  **paid ahead** on the last project it reaches and covers its next hours.
  The split is saved with the payment: hours logged later don't move it,
  only editing the payment's amount or its projects does. A fixed price is
  owed from its start date.
- A project that's paid in full can be **archived** (in its ⋮). It still
  counts in the totals and the charts, but it, its hours and its payments
  (the ones it shares with other projects too) can't be changed, and no
  hours can be added. The day it was archived is kept; **Unarchive** opens
  it again.
- The **overview** has the totals (still owed; earned and paid; this
  month's hours and money), then a card per company with what it owes and
  its projects that still owe (the paid-off ones and how many are archived
  on one grey line). **Log hours** starts on the open project of your
  latest hours.
- A **company's page** has three tabs: **Projects** (what it owes, its
  open projects in start order with a paid bar, or the archived ones with a
  switch above the list, and its charts), **Hours** (every line of hours by
  month) and **Payments** (its payments by month, each with its projects).
- A **project's page** shows its rate or price, start date, what it costs,
  what's paid and left, its charts and its hours by month.
- Charts you pick, arrange and give a period, on the overview, a company's
  Projects tab and a project's page: earned and paid over time, hours per
  month, earned per month, paid per month, per year, hours by project.
- Every project, line of hours and payment has a ⋮ menu with Edit and
  Delete, or a lock when an archived project keeps it from changing (tap it
  to see which). Deleting a project deletes its hours and what was paid for
  it: its payments, and its part of the ones it shares. Moving it to another
  company takes them along. Deleting a company deletes its projects, hours
  and payments. Deleting asks first.

### Rent

Rents and what's paid for them, month by month.

- A **rent** has a name, a currency (**EUR or SEK**), what it costs a
  month, a **first month** and an optional **last month**. Each month is
  due from its 1st: without a last month a new month comes on each 1st,
  and months that came while the app was closed are all there when it
  opens (months aren't stored; they're worked out from the rent).
- **Change rent** sets a new rent from a month on, until the next change
  (one a month; the first month's rent is the rent's own, under Edit
  rent).
- **Payments** are in EUR or SEK. One in the rent's other currency is
  saved with what it came to in the rent's currency at the **ECB rate of
  its date** (on a weekend, a holiday, or before the day's rates are out,
  the last rate before it), so later rates don't move it; without a
  connection it waits for the rate. A rent's payments **fill its months
  oldest first**; money beyond the months due so far is **paid ahead** and
  pays the next months as they come. The payment form shows what it comes
  to and what it pays, month by month.
- The **chip in the app bar** ("EUR ▾"), on the overview and on every
  rent's page, picks the currency Rent **shows** all its amounts in:
  totals, rents, months, payments, rent changes and charts. What's in the
  other currency is converted at today's ECB rate, in whole kronor or
  euros (as typed until the rate is there); a payment made in the picked
  currency shows exactly what was paid. The forms stay in the rent's or
  the payment's currency.
- The **overview** has the totals (unpaid; rent and paid so far; this
  month's rent), then a card per rent with what's unpaid, its unpaid
  months, and its paid-off months on one grey line. **Add payment** starts
  on the rent of your latest payment.
- A **rent's page** has three tabs: **Months** (what's unpaid, its
  charts, every month by year with what's left of it), **Payments** (by
  month, each converted one with its rate) and **Rent** (what it costs a
  month from each change on; **Change rent**).
- Charts you pick, arrange and give a period, on the overview and a rent's
  Months tab: rent and paid over time, paid per month, per year, rent per
  month.
- Every payment and rent change has a ⋮ menu with Edit and Delete.
  Deleting a rent deletes its payments and changes (it asks first). A
  rent's currency can't change once it has payments.

### Cars

Each car's kilometers, month by month, and its tyres.

- A **car** has a name, a licence plate, the day it was bought and what it
  cost, in **EUR or SEK**. The cost is saved with what it comes to in the
  other currency at the **ECB rate of the purchase date** (on a weekend or
  a holiday, the last rate before it), so it never moves; without a
  connection the form waits for the rate.
- **Add km**: the kilometers a car did in a month (one entry a month, from
  the month it was bought to this month). Every km in Cars (a month's, a
  set's already done, a fitting's km before) takes **one decimal**, typed
  with a point or a comma, and shows it only when it has one: 1,890.4 km,
  1,390 km.
- **Tyres**: a car can have a **summer**, a **winter** and an **all-year**
  set, each with its name, dimension and the km it had already done
  before you added it (optional). **Fit tyres** puts a set on from a day
  (one fitting a day, not before the car was bought); the set on before
  comes off then. Each month's km count for the set that was on: when the
  tyres change in the middle of a month, the fitting asks how many km the
  car did that month before it (they go to the set that came off) and the
  rest of the month's km go to the set put on. A set's km are what it had
  done before plus its share of every month while it was on; "this
  season" is since its latest fitting.
- **New tyres** of a kind replace its current set, which moves to **past
  tyres** with its km and dates. The current set of a kind is the one
  fitted first most recently (a set not fitted yet counts as the newest),
  so an older set added from history goes straight to past tyres.
- The **overview** has the totals: this year's km of every car, the latest
  month's and a month on average (over the months with km), and what the
  cars cost in one currency picked on the chip in the app bar, each cost
  at its own purchase date's rate. Then a card per car with its km and the
  tyres on it. **Add km** starts on the car of your latest month.
- A **car's page** has two tabs: **Kilometers** (the car and its cost,
  its km, its charts, and every month by year, a month whose tyres changed
  showing how its km were shared) and **Tyres** (the set on the car, a
  card per kind, past tyres, its charts and its fittings; **Fit tyres**).
- Charts you pick, arrange and give a period: km per month, km per year,
  total km over time (on the overview, for every car, and on a car's
  Kilometers tab), km by car (overview), and on a car's Tyres tab km per
  tyre set, tyre km over time, km per month by tyres and tyres on the car.
- Every month, set of tyres and fitting has a ⋮ menu with Edit and Delete
  (a kind's set also has New tyres). Deleting a car deletes its km, tyres
  and fittings; deleting a set deletes its fittings (both ask first).

## Backup

Settings → Backup has two rows:

- **Export backup** shares one JSON file with everything
  (`just_utilities_backup_<date>.json`): Stocks' stocks, purchases, charts
  and projections, Finances' balances, salaries, charts and currency of
  the totals, Projects' companies, projects, hours, payments, charts and
  picked currency, Rent's rents, rent changes, payments (with
  their conversions), charts and picked currency, and Cars' cars
  (with their costs' conversions), months of km, sets of tyres, fittings,
  charts and currency of the totals. The file holds
  those stores of the database record for record, exactly as the database
  keeps them. It opens the share sheet
  (Drive, mail, Quick Share or AirDrop, Files, …); Linux, whose share sheet
  can't take files, opens a Save dialog, and a browser that can't share
  files downloads it. Prices aren't in the file: they're fetched again.
- **Import backup** picks such a file and, before changing anything, says
  what it will add. It adds every purchase, chart, projection, balance,
  salary, company, project, line of hours, payment, rent, rent change,
  car, month of km, set of tyres and fitting whose id this device doesn't
  have (stocks are matched by their symbol)
  and never removes or changes anything here: something edited here keeps
  its edit, and something deleted here comes back if the backup still has
  it. A chart is left out when its screen or tab already shows that kind,
  a balance or salary when this device has another one for its month, hours
  and payments of a project that's archived here, a
  rent change when its rent has another for that month here, a rent's
  payments and changes when the rent is in another currency here than in
  the backup, a car's month of km or fitting when the car has another for
  that month or day here, or it's from before the car was bought (as the
  car is here). The currency picked on a chip is taken from the backup only
  when this device hasn't picked one. A utility the import adds something
  to is put on home.

The database and backup files share one format, and its version: now 5
(2 added the home list, and a database from before it puts on home every
utility that has data; 3 added other savings, and balances from before it
get 0; 4 added the projects a payment belongs to, and payments from before
it go to the oldest projects that owe, the oldest payment first; 5 added
the day a project was archived, and projects from before it are open).
When the format changes, the version goes up and one migration, in
a file of its own in `lib/src/services/migrations/` that says what it
changes, brings older data up to date: the database's when the app opens
it, and a backup's stores when it's imported. An app older than a backup
refuses it and asks to be updated. Backups from before version 3 (laid out
per utility) can't be imported: make a new one with an up-to-date app. The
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
                                 (each of these three has a folder per
                                 utility, stocks/, finances/, projects/,
                                 rent/ and cars/, and shared/ for what
                                 more than one utility or the app uses)
lib/src/services/database/       the database: the only folder that knows
                                 which engine it is (sembast)
lib/src/services/migrations/     the format changes, run on the database
                                 and on backups alike
lib/src/services/backup/         backup files: reading, writing, sharing
lib/src/services/prices/         Yahoo Finance and the ECB rates (Stocks'
                                 overall, Finances', Projects' and Rent's
                                 amounts, a Rent payment's date and a car's
                                 purchase date)
lib/src/services/routing/        go_router routes
lib/src/ui/screens/              every screen
lib/src/ui/widgets/shared/       widgets used by more than one screen
lib/src/ui/widgets/<screen>/     one screen's own widgets
lib/src/ui/theme/                colors and component styles
lib/src/utils/                   small helpers (formats, ids, text, cents)
test/                            tests
tool/app_icon/                   icon generator
web_dev_config.yaml              dev server proxy for /yahoo/
```
