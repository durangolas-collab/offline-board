import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'enums.dart';

enum ElementType { sticky, shape, text, line, image, frame }

ConnectorSide? _connectorSideFromName(dynamic value) {
  if (value is! String) return null;
  for (final side in ConnectorSide.values) {
    if (side.name == value) return side;
  }
  return null;
}

/// Точка на середине указанной стороны объекта.
Offset sideAnchorPoint(BoardElement element, ConnectorSide side) {
  final r = element.rect;
  return switch (side) {
    ConnectorSide.top => Offset(r.center.dx, r.top),
    ConnectorSide.right => Offset(r.right, r.center.dy),
    ConnectorSide.bottom => Offset(r.center.dx, r.bottom),
    ConnectorSide.left => Offset(r.left, r.center.dy),
  };
}

/// Ближайшая сторона объекта к точке [to].
ConnectorSide nearestSide(BoardElement element, Offset to) {
  var best = ConnectorSide.top;
  var bestDistance = double.infinity;
  for (final side in ConnectorSide.values) {
    final distance = (sideAnchorPoint(element, side) - to).distanceSquared;
    if (distance < bestDistance) {
      bestDistance = distance;
      best = side;
    }
  }
  return best;
}

/// Базовый класс для всего, что лежит на доске.
abstract class BoardElement {
  String id;
  final ElementType type;
  double x;
  double y;
  double width;
  double height;
  double rotation;
  double opacity;
  int z;
  String? groupId;
  String? frameId;
  bool locked;
  bool visible;

  BoardElement({
    required this.id,
    required this.type,
    this.x = 0,
    this.y = 0,
    this.width = 160,
    this.height = 100,
    this.rotation = 0,
    this.opacity = 1,
    this.z = 0,
    this.groupId,
    this.frameId,
    this.locked = false,
    this.visible = true,
  });

  Rect get rect => Rect.fromLTWH(x, y, width, height);
  Offset get center => Offset(x + width / 2, y + height / 2);

  /// Перемещение элемента. Линия переопределяет, чтобы двигать обе точки.
  void moveBy(double dx, double dy) {
    x += dx;
    y += dy;
  }

  /// Установка ограничивающего прямоугольника (для ресайза).
  void setBounds(Rect r) {
    x = r.left;
    y = r.top;
    width = r.width < 1 ? 1 : r.width;
    height = r.height < 1 ? 1 : r.height;
  }

  Map<String, dynamic> baseToJson() => <String, dynamic>{
        'id': id,
        'type': type.name,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'rotation': rotation,
        'opacity': opacity,
        'z': z,
        'groupId': groupId,
        'frameId': frameId,
        'locked': locked,
        'visible': visible,
      };

  void applyBaseFromJson(Map<String, dynamic> j) {
    id = j['id'] as String? ?? id;
    x = (j['x'] as num?)?.toDouble() ?? x;
    y = (j['y'] as num?)?.toDouble() ?? y;
    width = (j['width'] as num?)?.toDouble() ?? width;
    height = (j['height'] as num?)?.toDouble() ?? height;
    rotation = (j['rotation'] as num?)?.toDouble() ?? rotation;
    opacity = (j['opacity'] as num?)?.toDouble() ?? opacity;
    z = (j['z'] as num?)?.toInt() ?? z;
    groupId = j['groupId'] as String?;
    frameId = j['frameId'] as String?;
    locked = j['locked'] as bool? ?? locked;
    visible = j['visible'] as bool? ?? visible;
  }

  BoardElement copy();
  Map<String, dynamic> toJson();
}

// ---------------------------------------------------------------------------
// Стикер
// ---------------------------------------------------------------------------
class StickyElement extends BoardElement {
  String text;
  int color;
  int textColor;
  double fontSize;
  bool bold;
  TextAlign align;

  StickyElement({
    required super.id,
    super.x,
    super.y,
    super.width,
    super.height,
    super.rotation,
    super.opacity,
    super.z,
    super.groupId,
    super.frameId,
    super.locked,
    super.visible,
    this.text = '',
    this.color = 0xFFFFE566,
    this.textColor = 0xFF2B2E3A,
    this.fontSize = 18,
    this.bold = false,
    this.align = TextAlign.left,
  }) : super(type: ElementType.sticky);

  @override
  StickyElement copy() => StickyElement(
        id: id,
        x: x,
        y: y,
        width: width,
        height: height,
        rotation: rotation,
        opacity: opacity,
        z: z,
        groupId: groupId,
        frameId: frameId,
        locked: locked,
        visible: visible,
        text: text,
        color: color,
        textColor: textColor,
        fontSize: fontSize,
        bold: bold,
        align: align,
      );

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        ...baseToJson(),
        'text': text,
        'color': color,
        'textColor': textColor,
        'fontSize': fontSize,
        'bold': bold,
        'align': align.name,
      };

  factory StickyElement.fromJson(Map<String, dynamic> j) {
    final e = StickyElement(id: j['id'] as String? ?? '');
    e.applyBaseFromJson(j);
    e.text = j['text'] as String? ?? '';
    e.color = (j['color'] as num?)?.toInt() ?? e.color;
    e.textColor = (j['textColor'] as num?)?.toInt() ?? e.textColor;
    e.fontSize = (j['fontSize'] as num?)?.toDouble() ?? e.fontSize;
    e.bold = j['bold'] as bool? ?? e.bold;
    e.align = TextAlign.values.firstWhere(
      (a) => a.name == j['align'],
      orElse: () => TextAlign.left,
    );
    return e;
  }
}

// ---------------------------------------------------------------------------
// Фигура
// ---------------------------------------------------------------------------
class ShapeElement extends BoardElement {
  ShapeKind shape;
  int fillColor;
  int strokeColor;
  double strokeWidth;
  String text;
  int textColor;
  double fontSize;
  bool bold;

  ShapeElement({
    required super.id,
    super.x,
    super.y,
    super.width,
    super.height,
    super.rotation,
    super.opacity,
    super.z,
    super.groupId,
    super.frameId,
    super.locked,
    super.visible,
    this.shape = ShapeKind.rectangle,
    this.fillColor = 0xFFB8E6FF,
    this.strokeColor = 0xFF2B2E3A,
    this.strokeWidth = 2,
    this.text = '',
    this.textColor = 0xFF2B2E3A,
    this.fontSize = 16,
    this.bold = false,
  }) : super(type: ElementType.shape);

  @override
  ShapeElement copy() => ShapeElement(
        id: id,
        x: x,
        y: y,
        width: width,
        height: height,
        rotation: rotation,
        opacity: opacity,
        z: z,
        groupId: groupId,
        frameId: frameId,
        locked: locked,
        visible: visible,
        shape: shape,
        fillColor: fillColor,
        strokeColor: strokeColor,
        strokeWidth: strokeWidth,
        text: text,
        textColor: textColor,
        fontSize: fontSize,
        bold: bold,
      );

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        ...baseToJson(),
        'shape': shape.name,
        'fillColor': fillColor,
        'strokeColor': strokeColor,
        'strokeWidth': strokeWidth,
        'text': text,
        'textColor': textColor,
        'fontSize': fontSize,
        'bold': bold,
      };

  factory ShapeElement.fromJson(Map<String, dynamic> j) {
    final e = ShapeElement(id: j['id'] as String? ?? '');
    e.applyBaseFromJson(j);
    e.shape = ShapeKind.values.firstWhere(
      (s) => s.name == j['shape'],
      orElse: () => ShapeKind.rectangle,
    );
    e.fillColor = (j['fillColor'] as num?)?.toInt() ?? e.fillColor;
    e.strokeColor = (j['strokeColor'] as num?)?.toInt() ?? e.strokeColor;
    e.strokeWidth = (j['strokeWidth'] as num?)?.toDouble() ?? e.strokeWidth;
    e.text = j['text'] as String? ?? '';
    e.textColor = (j['textColor'] as num?)?.toInt() ?? e.textColor;
    e.fontSize = (j['fontSize'] as num?)?.toDouble() ?? e.fontSize;
    e.bold = j['bold'] as bool? ?? e.bold;
    return e;
  }
}

// ---------------------------------------------------------------------------
// Текст
// ---------------------------------------------------------------------------
class TextElement extends BoardElement {
  String text;
  int color;
  double fontSize;
  bool bold;
  bool italic;
  TextAlign align;

  TextElement({
    required super.id,
    super.x,
    super.y,
    super.width,
    super.height,
    super.rotation,
    super.opacity,
    super.z,
    super.groupId,
    super.frameId,
    super.locked,
    super.visible,
    this.text = 'Текст',
    this.color = 0xFF2B2E3A,
    this.fontSize = 24,
    this.bold = false,
    this.italic = false,
    this.align = TextAlign.left,
  }) : super(type: ElementType.text);

  @override
  TextElement copy() => TextElement(
        id: id,
        x: x,
        y: y,
        width: width,
        height: height,
        rotation: rotation,
        opacity: opacity,
        z: z,
        groupId: groupId,
        frameId: frameId,
        locked: locked,
        visible: visible,
        text: text,
        color: color,
        fontSize: fontSize,
        bold: bold,
        italic: italic,
        align: align,
      );

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        ...baseToJson(),
        'text': text,
        'color': color,
        'fontSize': fontSize,
        'bold': bold,
        'italic': italic,
        'align': align.name,
      };

  factory TextElement.fromJson(Map<String, dynamic> j) {
    final e = TextElement(id: j['id'] as String? ?? '');
    e.applyBaseFromJson(j);
    e.text = j['text'] as String? ?? '';
    e.color = (j['color'] as num?)?.toInt() ?? e.color;
    e.fontSize = (j['fontSize'] as num?)?.toDouble() ?? e.fontSize;
    e.bold = j['bold'] as bool? ?? e.bold;
    e.italic = j['italic'] as bool? ?? e.italic;
    e.align = TextAlign.values.firstWhere(
      (a) => a.name == j['align'],
      orElse: () => TextAlign.left,
    );
    return e;
  }
}

// ---------------------------------------------------------------------------
// Линия / стрелка (связь)
// ---------------------------------------------------------------------------
class LineElement extends BoardElement {
  Offset start;
  Offset end;
  int color;
  double strokeWidth;
  bool startArrow;
  bool endArrow;
  String? fromId;
  String? toId;
  ConnectorSide? fromSide;
  ConnectorSide? toSide;

  LineElement({
    required super.id,
    required this.start,
    required this.end,
    super.rotation,
    super.opacity,
    super.z,
    super.groupId,
    super.frameId,
    super.locked,
    super.visible,
    this.color = 0xFF2B2E3A,
    this.strokeWidth = 3,
    this.startArrow = false,
    this.endArrow = true,
    this.fromId,
    this.toId,
    this.fromSide,
    this.toSide,
  }) : super(
          type: ElementType.line,
          x: start.dx,
          y: start.dy,
          width: (end.dx - start.dx).abs(),
          height: (end.dy - start.dy).abs(),
        );

  @override
  Rect get rect => Rect.fromPoints(start, end);

  @override
  void moveBy(double dx, double dy) {
    start = start.translate(dx, dy);
    end = end.translate(dx, dy);
    x = rect.left;
    y = rect.top;
    width = rect.width;
    height = rect.height;
  }

  @override
  void setBounds(Rect r) {
    final old = rect;
    double mapX(double v) => old.width == 0 ? r.left : r.left + (v - old.left) / old.width * r.width;
    double mapY(double v) => old.height == 0 ? r.top : r.top + (v - old.top) / old.height * r.height;
    start = Offset(mapX(start.dx), mapY(start.dy));
    end = Offset(mapX(end.dx), mapY(end.dy));
    x = r.left;
    y = r.top;
    width = r.width < 1 ? 1 : r.width;
    height = r.height < 1 ? 1 : r.height;
  }

  @override
  LineElement copy() => LineElement(
        id: id,
        start: start,
        end: end,
        rotation: rotation,
        opacity: opacity,
        z: z,
        groupId: groupId,
        frameId: frameId,
        locked: locked,
        visible: visible,
        color: color,
        strokeWidth: strokeWidth,
        startArrow: startArrow,
        endArrow: endArrow,
        fromId: fromId,
        toId: toId,
        fromSide: fromSide,
        toSide: toSide,
      );

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        ...baseToJson(),
        'start': <double>[start.dx, start.dy],
        'end': <double>[end.dx, end.dy],
        'color': color,
        'strokeWidth': strokeWidth,
        'startArrow': startArrow,
        'endArrow': endArrow,
        'fromId': fromId,
        'toId': toId,
        'fromSide': fromSide?.name,
        'toSide': toSide?.name,
      };

  factory LineElement.fromJson(Map<String, dynamic> j) {
    final s = j['start'] as List<dynamic>? ?? <dynamic>[0, 0];
    final e = j['end'] as List<dynamic>? ?? <dynamic>[0, 0];
    final el = LineElement(
      id: j['id'] as String? ?? '',
      start: Offset((s[0] as num).toDouble(), (s[1] as num).toDouble()),
      end: Offset((e[0] as num).toDouble(), (e[1] as num).toDouble()),
    );
    el.applyBaseFromJson(j);
    // applyBaseFromJson может перезаписать x/y/width/height — синхронизируем.
    el.start = Offset((s[0] as num).toDouble(), (s[1] as num).toDouble());
    el.end = Offset((e[0] as num).toDouble(), (e[1] as num).toDouble());
    el.color = (j['color'] as num?)?.toInt() ?? el.color;
    el.strokeWidth = (j['strokeWidth'] as num?)?.toDouble() ?? el.strokeWidth;
    el.startArrow = j['startArrow'] as bool? ?? el.startArrow;
    el.endArrow = j['endArrow'] as bool? ?? el.endArrow;
    el.fromId = j['fromId'] as String?;
    el.toId = j['toId'] as String?;
    el.fromSide = _connectorSideFromName(j['fromSide']);
    el.toSide = _connectorSideFromName(j['toSide']);
    return el;
  }
}

// ---------------------------------------------------------------------------
// Изображение
// ---------------------------------------------------------------------------
class ImageElement extends BoardElement {
  String base64;
  String mime;
  BoxFit fit;
  String? name;

  ImageElement({
    required super.id,
    required this.base64,
    super.x,
    super.y,
    super.width,
    super.height,
    super.rotation,
    super.opacity,
    super.z,
    super.groupId,
    super.frameId,
    super.locked,
    super.visible,
    this.mime = 'image/png',
    this.fit = BoxFit.contain,
    this.name,
  }) : super(type: ElementType.image);

  Uint8List get bytes => base64Decode(base64);

  @override
  ImageElement copy() => ImageElement(
        id: id,
        base64: base64,
        x: x,
        y: y,
        width: width,
        height: height,
        rotation: rotation,
        opacity: opacity,
        z: z,
        groupId: groupId,
        frameId: frameId,
        locked: locked,
        visible: visible,
        mime: mime,
        fit: fit,
        name: name,
      );

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        ...baseToJson(),
        'data': base64,
        'mime': mime,
        'fit': fit.name,
        'name': name,
      };

  factory ImageElement.fromJson(Map<String, dynamic> j) {
    final e = ImageElement(
      id: j['id'] as String? ?? '',
      base64: j['data'] as String? ?? '',
    );
    e.applyBaseFromJson(j);
    e.mime = j['mime'] as String? ?? e.mime;
    e.name = j['name'] as String?;
    e.fit = BoxFit.values.firstWhere(
      (f) => f.name == j['fit'],
      orElse: () => BoxFit.contain,
    );
    return e;
  }
}

// ---------------------------------------------------------------------------
// Фрейм
// ---------------------------------------------------------------------------
class FrameElement extends BoardElement {
  String title;
  int color;

  FrameElement({
    required super.id,
    super.x,
    super.y,
    super.width,
    super.height,
    super.rotation,
    super.opacity,
    super.z,
    super.groupId,
    super.frameId,
    super.locked,
    super.visible,
    this.title = 'Фрейм',
    this.color = 0xFF9AA3B8,
  }) : super(type: ElementType.frame);

  @override
  FrameElement copy() => FrameElement(
        id: id,
        x: x,
        y: y,
        width: width,
        height: height,
        rotation: rotation,
        opacity: opacity,
        z: z,
        groupId: groupId,
        frameId: frameId,
        locked: locked,
        visible: visible,
        title: title,
        color: color,
      );

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        ...baseToJson(),
        'title': title,
        'color': color,
      };

  factory FrameElement.fromJson(Map<String, dynamic> j) {
    final e = FrameElement(id: j['id'] as String? ?? '');
    e.applyBaseFromJson(j);
    e.title = j['title'] as String? ?? '';
    e.color = (j['color'] as num?)?.toInt() ?? e.color;
    return e;
  }
}

// ---------------------------------------------------------------------------
// Фабрика
// ---------------------------------------------------------------------------
BoardElement elementFromJson(Map<String, dynamic> j) {
  switch (j['type'] as String?) {
    case 'sticky':
      return StickyElement.fromJson(j);
    case 'shape':
      return ShapeElement.fromJson(j);
    case 'text':
      return TextElement.fromJson(j);
    case 'line':
      return LineElement.fromJson(j);
    case 'image':
      return ImageElement.fromJson(j);
    case 'frame':
      return FrameElement.fromJson(j);
    default:
      // Неизвестный тип — не теряем элемент целиком, превращаем в стикер.
      return StickyElement.fromJson(j);
  }
}

String describeElement(BoardElement e) => switch (e) {
      StickyElement() => 'Стикер',
      ShapeElement(:final shape) => 'Фигура (${shape.label})',
      TextElement() => 'Текст',
      LineElement() => 'Связь',
      ImageElement() => 'Изображение',
      FrameElement() => 'Фрейм',
      _ => 'Элемент',
    };

/// Весь текст объекта, который можно скопировать в буфер обмена.
String elementText(BoardElement e) {
  if (e is StickyElement) return e.text;
  if (e is TextElement) return e.text;
  if (e is ShapeElement) return e.text;
  return '';
}
