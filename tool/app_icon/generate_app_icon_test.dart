// Draws the app icon's source images into assets/icon/, and the Linux
// window icon, which flutter_launcher_icons doesn't make. Run with
//   flutter test tool/app_icon/generate_app_icon_test.dart
// then `dart run flutter_launcher_icons` makes every other platform's icons
// from them. It is a test only so that dart:ui can render; `flutter test`
// (test/) doesn't run it.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// The toolbox is drawn on a 120-unit tile, as in the chosen concept.
const _tile = 120.0;
const _tileRadius = 26.0;

/// Center of the toolbox (handle top to body bottom) on the tile.
const _glyphCenter = ui.Offset(60, 62.5);

/// Half the diagonal of the toolbox's bounds (84 × 75 units).
const _glyphHalfDiagonal = 56.3;

const _indigo = ui.Color(0xFF4338CA);
const _amber = ui.Color(0xFFFBBF24);
const _white = ui.Color(0xFFFFFFFF);

const _size = 1024;
const _outDir = 'assets/icon';

void main() {
  test('generate app icon sources', () async {
    // Android (before adaptive icons) and Windows: the rounded tile.
    await _write('icon.png', (canvas) {
      _drawTile(canvas, ui.Offset.zero, _size.toDouble());
    });

    // Web: a full-bleed square, as its icons double as maskable ones; the
    // toolbox stays inside the maskable safe circle (80 % of the width).
    await _write('icon_web.png', (canvas) {
      _fillSquare(canvas);
      _placeInCircle(canvas, radius: _size * 0.4);
      _drawGlyph(canvas);
    });

    // iOS: a full-bleed square (iOS rounds it), and iOS 18's dark (no
    // background, the system draws it) and tinted (one color) variants.
    await _write('icon_ios.png', (canvas) {
      _fillSquare(canvas);
      canvas.scale(_size / _tile);
      _drawGlyph(canvas);
    });
    await _write('icon_ios_dark.png', (canvas) {
      canvas.scale(_size / _tile);
      _drawGlyph(canvas);
    });
    await _write('icon_ios_tinted.png', (canvas) {
      canvas.scale(_size / _tile);
      _drawGlyph(canvas, singleColor: true);
    });

    // macOS: the tile inside Apple's margins (824 of 1024 px).
    await _write('icon_macos.png', (canvas) {
      _drawTile(canvas, const ui.Offset(100, 100), 824);
    });

    // Linux: the window icon, installed into the bundle by linux/CMakeLists.
    await _write('app_icon.png', size: 256, dir: 'linux/runner/resources', (
      canvas,
    ) {
      _drawTile(canvas, ui.Offset.zero, 256);
    });

    // Android adaptive icon layers (108 dp canvas, background color set in
    // flutter_launcher_icons.yaml): the toolbox fits the 66 dp safe circle.
    const adaptiveSafeRadius = _size * 33 / 108;
    await _write('icon_foreground.png', (canvas) {
      _placeInCircle(canvas, radius: adaptiveSafeRadius);
      _drawGlyph(canvas);
    });
    await _write('icon_monochrome.png', (canvas) {
      _placeInCircle(canvas, radius: adaptiveSafeRadius);
      _drawGlyph(canvas, singleColor: true);
    });
  });
}

void _drawTile(ui.Canvas canvas, ui.Offset origin, double size) {
  canvas.save();
  canvas.translate(origin.dx, origin.dy);
  canvas.scale(size / _tile);
  canvas.drawRRect(
    ui.RRect.fromRectAndRadius(
      const ui.Rect.fromLTWH(0, 0, _tile, _tile),
      const ui.Radius.circular(_tileRadius),
    ),
    ui.Paint()..color = _indigo,
  );
  _drawGlyph(canvas);
  canvas.restore();
}

void _fillSquare(ui.Canvas canvas) {
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, _size.toDouble(), _size.toDouble()),
    ui.Paint()..color = _indigo,
  );
}

/// Scales and centers the glyph so it fits a circle of [radius] around the
/// canvas center.
void _placeInCircle(ui.Canvas canvas, {required double radius}) {
  final scale = radius / _glyphHalfDiagonal;
  canvas.translate(
    _size / 2 - _glyphCenter.dx * scale,
    _size / 2 - _glyphCenter.dy * scale,
  );
  canvas.scale(scale);
}

/// The toolbox: handle, body, latch and a rising chart line. With
/// [singleColor] it is a white silhouette with the latch and the line cut
/// out (Android's themed icon, iOS's tinted icon).
void _drawGlyph(ui.Canvas canvas, {bool singleColor = false}) {
  canvas.saveLayer(const ui.Rect.fromLTWH(0, 0, _tile, _tile), ui.Paint());

  final handle = ui.Path()
    ..moveTo(44, 50)
    ..lineTo(44, 34)
    ..quadraticBezierTo(44, 28, 50, 28)
    ..lineTo(70, 28)
    ..quadraticBezierTo(76, 28, 76, 34)
    ..lineTo(76, 50);
  canvas.drawPath(
    handle,
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = ui.StrokeCap.round
      ..color = _white,
  );
  canvas.drawRRect(
    ui.RRect.fromRectAndRadius(
      const ui.Rect.fromLTWH(18, 48, 84, 52),
      const ui.Radius.circular(8),
    ),
    ui.Paint()..color = _white,
  );

  ui.Paint detail(ui.Color color) => singleColor
      ? (ui.Paint()..blendMode = ui.BlendMode.clear)
      : (ui.Paint()..color = color);

  canvas.drawRRect(
    ui.RRect.fromRectAndRadius(
      const ui.Rect.fromLTWH(54, 54, 12, 10),
      const ui.Radius.circular(2),
    ),
    detail(_amber),
  );
  final chart = ui.Path()
    ..moveTo(30, 90)
    ..lineTo(46, 80)
    ..lineTo(60, 86)
    ..lineTo(88, 70);
  canvas.drawPath(
    chart,
    detail(_indigo)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round,
  );

  canvas.restore();
}

Future<void> _write(
  String name,
  void Function(ui.Canvas canvas) paint, {
  int size = _size,
  String dir = _outDir,
}) async {
  final recorder = ui.PictureRecorder();
  paint(ui.Canvas(recorder));
  final image = await recorder.endRecording().toImage(size, size);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  Directory(dir).createSync(recursive: true);
  File('$dir/$name').writeAsBytesSync(png!.buffer.asUint8List());
}
