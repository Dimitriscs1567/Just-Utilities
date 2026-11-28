# Just Utilities

Everyday utilities in one Flutter app, for Android, iOS, web, Windows, macOS
and Linux.

The home screen is a grid of utilities; each opens full screen and back leads
home. Settings has the theme (System, Light or Dark).

## Utilities

### Stocks (in progress)

Tracks stock purchases and how they're doing, per stock and overall:

- add each purchase (date, amount, price per share; the shares are
  calculated),
- current prices from Yahoo Finance, fetched at every app start and with a
  refresh button,
- each stock in its own currency, the overall in € (ECB rates),
- value, invested, profit and today's change, per stock and overall, and each
  purchase's profit,
- projections to a target date (from your return, or a fixed yearly rate you
  choose, with optional monthly contributions),
- charts you pick from a list, and yearly earnings saved after each year,
- backup export/import to move data between devices.

Step 1 has the app's shell, theme and icon; the Stocks screens follow in the
next steps (see `CLAUDE.md` → Status).

## Getting started

Requires Flutter 3.50 or newer (Dart 3.14).

```bash
flutter pub get
flutter run -d chrome      # or: windows, macos, linux, an Android/iOS device
flutter test
```

Data is stored on each device (sembast); preferences use shared_preferences.

## Web hosting

The web build uses path URLs (`/stocks` rather than `/#/stocks`), so the web
server must serve `index.html` for paths that aren't files. With nginx:

```nginx
server {
    # ...
    root /var/www/just_utilities;   # the contents of build/web

    location / {
        try_files $uri $uri/ /index.html;
    }
}
```

Build with `flutter build web` and copy `build/web/` to the server. If the app
is served from a sub-path, build with `--base-href /sub/path/`.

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
lib/main.dart            start-up
lib/src/app.dart         MaterialApp, theme, router
lib/src/core/            preferences
lib/src/routing/         go_router routes
lib/src/theme/           colors and component styles
lib/src/ui/              home, settings
lib/src/utilities/       one folder per utility (stocks/)
test/                    tests
tool/app_icon/           icon generator
```
