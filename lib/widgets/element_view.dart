import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/board_element.dart';
import '../models/enums.dart';
import '../utils/color_utils.dart';
import '../utils/link_utils.dart';

/// Отображение одного элемента доски. Виджет сам не обрабатывает жесты —
/// ими управляет BoardCanvas через hit-testing.
class ElementView extends StatelessWidget {
  final BoardElement element;
  final bool selected;

  const ElementView({
    super.key,
    required this.element,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!element.visible) return const SizedBox.shrink();

    final content = switch (element) {
      StickyElement e => _sticky(context, e),
      ShapeElement e => _shape(e),
      TextElement e => _text(e),
      LineElement e => _line(e),
      ImageElement e => _image(e),
      FrameElement e => _frame(e),
      _ => const SizedBox.shrink(),
    };

    return Opacity(
      opacity: element.opacity.clamp(0.0, 1.0).toDouble(),
      child: Transform.rotate(
        angle: element.rotation * 3.141592653589793 / 180,
        alignment: Alignment.center,
        child: content,
      ),
    );
  }

  Widget _sticky(BuildContext context, StickyElement e) {
    final style = TextStyle(
      color: intToColor(e.textColor),
      fontSize: e.fontSize,
      fontWeight: e.bold ? FontWeight.bold : FontWeight.normal,
      height: 1.25,
    );
    final alignment = switch (e.align) {
      TextAlign.center => Alignment.topCenter,
      TextAlign.right || TextAlign.end => Alignment.topRight,
      _ => Alignment.topLeft,
    };
    return Container(
      width: e.width,
      height: e.height,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: intToColor(e.color),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withOpacity(0.16),
            blurRadius: selected ? 14 : 8,
            offset: const Offset(1, 3),
          ),
        ],
        border: selected
            ? Border.all(color: const Color(0xFF4262F5), width: 2)
            : null,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (e.text.isEmpty) return const SizedBox.expand();
          final width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : math.max(1.0, e.width - 24);
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: alignment,
            child: SizedBox(
              width: width,
              child: Text.rich(
                buildLinkText(e.text, style),
                textAlign: e.align,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _shape(ShapeElement e) {
    return SizedBox(
      width: e.width,
      height: e.height,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: CustomPaint(
              painter: _ShapePainter(element: e, selected: selected),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Center(
                child: Text.rich(
                  buildLinkText(
                    e.text,
                    TextStyle(
                      color: intToColor(e.textColor),
                      fontSize: e.fontSize,
                      fontWeight: e.bold ? FontWeight.bold : FontWeight.normal,
                      height: 1.2,
                    ),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _text(TextElement e) {
    final style = TextStyle(
      color: intToColor(e.color),
      fontSize: e.fontSize,
      fontWeight: e.bold ? FontWeight.bold : FontWeight.normal,
      fontStyle: e.italic ? FontStyle.italic : FontStyle.normal,
      height: 1.2,
      decoration: selected ? TextDecoration.underline : null,
    );
    return SizedBox(
      width: e.width,
      height: e.height,
      child: Text.rich(
        buildLinkText(e.text, style),
        textAlign: e.align,
      ),
    );
  }

  Widget _line(LineElement e) {
    return SizedBox(
      width: e.width + 4,
      height: e.height + 4,
      child: CustomPaint(
        painter: _LinePainter(element: e, selected: selected),
      ),
    );
  }

  Widget _image(ImageElement e) {
    return Container(
      width: e.width,
      height: e.height,
      decoration: BoxDecoration(
        border: selected ? Border.all(color: const Color(0xFF4262F5), width: 2) : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: Image.memory(
          e.bytes,
          fit: e.fit,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => Container(
            color: Colors.grey.shade300,
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image_outlined),
          ),
        ),
      ),
    );
  }

  Widget _frame(FrameElement e) {
    return SizedBox(
      width: e.width,
      height: e.height,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: selected ? const Color(0xFF4262F5) : intToColor(e.color),
                  width: selected ? 2 : 1.5,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          Positioned(
            left: 8,
            top: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              color: intToColor(e.color).withOpacity(0.12),
              child: Text(
                e.title,
                style: TextStyle(
                  color: selected ? const Color(0xFF4262F5) : intToColor(e.color),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShapePainter extends CustomPainter {
  final ShapeElement element;
  final bool selected;

  _ShapePainter({required this.element, required this.selected});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final path = _buildPath(element.shape, rect);
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..color = intToColor(element.fillColor);
    canvas.drawPath(path, paint);
    if (selected) {
      final halo = Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0x334262F5)
        ..strokeWidth = element.strokeWidth + 4;
      canvas.drawPath(path, halo);
    }
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..color = intToColor(element.strokeColor)
      ..strokeWidth = element.strokeWidth;
    canvas.drawPath(path, outline);
  }

  static Path _buildPath(ShapeKind kind, Rect r) {
    final path = Path();
    switch (kind) {
      case ShapeKind.rectangle:
        path.addRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)));
        break;
      case ShapeKind.ellipse:
        path.addOval(r);
        break;
      case ShapeKind.triangle:
        path
          ..moveTo(r.center.dx, r.top)
          ..lineTo(r.right, r.bottom)
          ..lineTo(r.left, r.bottom)
          ..close();
        break;
      case ShapeKind.diamond:
        path
          ..moveTo(r.center.dx, r.top)
          ..lineTo(r.right, r.center.dy)
          ..lineTo(r.center.dx, r.bottom)
          ..lineTo(r.left, r.center.dy)
          ..close();
        break;
    }
    return path;
  }

  @override
  bool shouldRepaint(covariant _ShapePainter old) => true;
}

class _LinePainter extends CustomPainter {
  final LineElement element;
  final bool selected;

  _LinePainter({required this.element, required this.selected});

  @override
  void paint(Canvas canvas, Size size) {
    // Элемент уже позиционирован по левому верхнему углу rect,
    // поэтому вычитаем его из абсолютных координат точек.
    final start = element.start - Offset(element.rect.left - 2, element.rect.top - 2);
    final end = element.end - Offset(element.rect.left - 2, element.rect.top - 2);
    final color = intToColor(element.color);
    if (selected) {
      final halo = Paint()
        ..color = const Color(0x334262F5)
        ..strokeWidth = element.strokeWidth + 6
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(start, end, halo);
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = element.strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(start, end, paint);
    if (element.endArrow) _drawArrow(canvas, start, end, color, element.strokeWidth, false);
    if (element.startArrow) _drawArrow(canvas, start, end, color, element.strokeWidth, true);
  }

  static void _drawArrow(
    Canvas canvas,
    Offset start,
    Offset end,
    Color color,
    double strokeWidth,
    bool atStart,
  ) {
    final from = atStart ? end : start;
    final to = atStart ? start : end;
    final angle = (to - from).direction;
    final len = 10 + strokeWidth * 2;
    final a = angle + 2.6;
    final b = angle - 2.6;
    final p1 = to + Offset(math.cos(a), math.sin(a)) * len;
    final p2 = to + Offset(math.cos(b), math.sin(b)) * len;
    final path = Path()
      ..moveTo(to.dx, to.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => true;
}
