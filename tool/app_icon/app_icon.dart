// The app icon: a steaming terracotta bowl with a saffron bookmark ribbon,
// for "recipes you've saved", on a cream ground.
//
// Drawn in Android's 108dp adaptive-icon units and scaled to a square canvas
// of side `s`. Launchers show only the central 72dp, cropped to any shape, so
// the artwork stays near the middle.
import 'dart:ui';

const _cream = Color(0xFFFBF1E6);
const _creamEdge = Color(0xFFEFD9C4);
const _terracotta = Color(0xFFB5452B);
const _terracottaDeep = Color(0xFF8F3019);
const _glaze = Color(0xFFE98A6C);
const _saffron = Color(0xFFF2B23A);

/// Runs [draw] in 108-unit adaptive-icon coordinates.
void _inUnits(Canvas canvas, double s, void Function() draw) {
  canvas
    ..save()
    ..scale(s / 108);
  draw();
  canvas.restore();
}

void paintBackground(Canvas canvas, double s) => _inUnits(canvas, s, () {
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 108, 108),
    Paint()
      ..shader = Gradient.radial(const Offset(54, 38), 81, [
        _cream,
        _creamEdge,
      ]),
  );
});

final _ribbon = Path()
  ..moveTo(66, 28)
  ..lineTo(77, 28)
  ..lineTo(77, 50)
  ..lineTo(71.5, 45.5)
  ..lineTo(66, 50)
  ..close();

Path _steam(double x, double y) => Path()
  ..moveTo(x, y)
  ..relativeCubicTo(-3, -4, 3, -6, 0, -10);

final _bowl = Path()
  ..moveTo(30, 53)
  ..lineTo(78, 53)
  ..cubicTo(78, 67, 68, 77, 54, 77)
  ..cubicTo(40, 77, 30, 67, 30, 53)
  ..close();

final _rim = Path()
  ..moveTo(30, 53)
  ..lineTo(78, 53)
  ..cubicTo(78, 55, 77.7, 56.5, 77.3, 58)
  ..lineTo(30.7, 58)
  ..cubicTo(30.3, 56.5, 30, 55, 30, 53)
  ..close();

final _foot = RRect.fromRectAndRadius(
  const Rect.fromLTWH(45, 76, 18, 4),
  const Radius.circular(2),
);

final _highlight = Path()
  ..moveTo(36, 62)
  ..cubicTo(39, 67, 44, 70, 50, 71);

Paint _stroke(Color colour, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..color = colour;

/// The bowl, steam and ribbon on a transparent layer.
void paintForeground(Canvas canvas, double s) => _inUnits(canvas, s, () {
  canvas.drawPath(_ribbon, Paint()..color = _saffron);
  final steam = _stroke(_terracotta.withValues(alpha: .75), 3);
  canvas
    ..drawPath(_steam(46, 44), steam)
    ..drawPath(_steam(55, 42), steam)
    ..drawPath(_bowl, Paint()..color = _terracotta)
    ..drawPath(_rim, Paint()..color = _terracottaDeep)
    ..drawRRect(_foot, Paint()..color = _terracottaDeep)
    ..drawPath(_highlight, _stroke(_glaze, 2));
});

/// The same shapes in one colour, for Android 13+ themed icons (only the
/// alpha is used; the launcher tints it).
void paintMonochrome(Canvas canvas, double s) => _inUnits(canvas, s, () {
  const white = Color(0xFFFFFFFF);
  final fill = Paint()..color = white;
  final steam = _stroke(white, 3);
  canvas
    ..drawPath(_ribbon, fill)
    ..drawPath(_steam(46, 44), steam)
    ..drawPath(_steam(55, 42), steam)
    ..drawPath(_bowl, fill)
    ..drawRRect(_foot, fill);
});

/// Background and foreground together, for square (non-adaptive) icons.
void paintIcon(Canvas canvas, double s) {
  paintBackground(canvas, s);
  paintForeground(canvas, s);
}
