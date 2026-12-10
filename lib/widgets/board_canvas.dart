import 'dart:convert';
import 'dart:io' as io;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/board.dart';
import '../models/board_element.dart';
import '../models/enums.dart';
import '../providers/board_provider.dart';
import '../utils/color_utils.dart';
import '../utils/link_utils.dart';
import 'element_view.dart';
import 'link_preview.dart';

/// Координаты доски могут быть отрицательными — сдвигаем их в положительную
/// область для виджетов, а при отрисовке компенсируем сдвиг в матрице.
const double kOrigin = 50000;

enum _InteractionKind { move, resize, create, marquee, pan, connector }

class _Snapshot {
  double x;
  double y;
  double w;
  double h;
  Offset? start;
  Offset? end;

  _Snapshot(this.x, this.y, this.w, this.h, this.start, this.end);
}

class _Interaction {
  final _InteractionKind kind;
  final Offset startBoard;
  Offset startScreen;
  ResizeHandle? handle;
  Rect? startBounds;
  final Map<String, _Snapshot> snapshots = <String, _Snapshot>{};
  BoardElement? preview;
  Offset? lineStart;
  String? fromId;
  ConnectorSide? fromSide;
  bool historyPushed = false;

  _Interaction({required this.kind, required this.startBoard, required this.startScreen});
}

class BoardCanvas extends StatefulWidget {
  final BoardProvider provider;
  final VoidCallback onOpenComments;

  const BoardCanvas({
    super.key,
    required this.provider,
    required this.onOpenComments,
  });

  @override
  BoardCanvasState createState() => BoardCanvasState();
}

class BoardCanvasState extends State<BoardCanvas> {
  BoardProvider get p => widget.provider;
  Board? get board => p.board;

  Offset _pan = Offset.zero;
  double _zoom = 1.0;

  final Map<int, Offset> _pointers = <int, Offset>{};
  final Map<int, PointerDeviceKind> _pointerKinds = <int, PointerDeviceKind>{};
  double? _pinchDistance;
  Offset? _pinchMidpoint;

  _Interaction? _interaction;
  Rect? _marquee;
  Offset _cursor = Offset.zero;
  bool _spaceDown = false;

  DateTime _lastTapTime = DateTime.fromMillisecondsSinceEpoch(0);
  Offset _lastTapPosition = Offset.zero;

  final TextEditingController _editController = TextEditingController();
  final FocusNode _editFocus = FocusNode();

  Offset toBoard(Offset screen) => Offset(
        (screen.dx - _pan.dx) / _zoom,
        (screen.dy - _pan.dy) / _zoom,
      );

  Offset toScreen(Offset point) => Offset(
        point.dx * _zoom + _pan.dx,
        point.dy * _zoom + _pan.dy,
      );

  Rect toScreenRect(Rect rect) => Rect.fromLTWH(
        rect.left * _zoom + _pan.dx,
        rect.top * _zoom + _pan.dy,
        rect.width * _zoom,
        rect.height * _zoom,
      );

  @override
  void dispose() {
    _editController.dispose();
    _editFocus.dispose();
    super.dispose();
  }

  void _zoomAt(Offset focal, double factor) {
    final before = toBoard(focal);
    final next = (_zoom * factor).clamp(0.15, 6.0).toDouble();
    setState(() {
      _zoom = next;
      _pan = focal - before * _zoom;
    });
  }

  void zoomIn() => _zoomAt(MediaQuery.of(context).size.center(Offset.zero), 1.2);

  void zoomOut() => _zoomAt(MediaQuery.of(context).size.center(Offset.zero), 1 / 1.2);

  void resetZoom() {
    setState(() {
      _zoom = 1;
      _pan = Offset.zero;
    });
  }

  void fitToContent() {
    final elements = board?.elements ?? <BoardElement>[];
    if (elements.isEmpty) {
      setState(() {
        _zoom = 1;
        _pan = Offset.zero;
      });
      return;
    }
    double left = double.infinity;
    double top = double.infinity;
    double right = double.negativeInfinity;
    double bottom = double.negativeInfinity;
    for (final e in elements) {
      final r = e.rect;
      left = math.min(left, r.left);
      top = math.min(top, r.top);
      right = math.max(right, r.right);
      bottom = math.max(bottom, r.bottom);
    }
    final size = MediaQuery.of(context).size;
    final content = Rect.fromLTRB(left - 60, top - 60, right + 60, bottom + 60);
    final scale = math.min(size.width / content.width, size.height / content.height).clamp(0.15, 2.0).toDouble();
    setState(() {
      _zoom = scale;
      _pan = Offset(
        size.width / 2 - content.center.dx * scale,
        size.height / 2 - content.center.dy * scale,
      );
    });
  }

  // -------------------------------------------------------------------------
  // Hit-testing
  // -------------------------------------------------------------------------
  BoardElement? hitTest(Offset point) {
    final list = board?.sortedElements.reversed.toList() ?? <BoardElement>[];
    for (final e in list) {
      if (!e.visible) continue;
      if (e is LineElement) {
        final distance = _distanceToSegment(point, e.start, e.end);
        if (distance < 10 / _zoom + e.strokeWidth) return e;
      } else if (e is FrameElement) {
        // Фрейм ловит клики только рядом с рамкой, чтобы не блокировать содержимое.
        final r = e.rect;
        final border = 12 / _zoom;
        final nearBorder = (point.dx - r.left).abs() < border ||
            (point.dx - r.right).abs() < border ||
            (point.dy - r.top).abs() < border ||
            (point.dy - r.bottom).abs() < border;
        if (r.contains(point) && nearBorder) return e;
      } else if (e.rect.contains(point)) {
        return e;
      }
    }
    return null;
  }

  static double _distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final len2 = ab.distanceSquared;
    if (len2 == 0) return (p - a).distance;
    var t = ((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2;
    t = t.clamp(0.0, 1.0).toDouble();
    return (p - (a + ab * t)).distance;
  }

  Rect? get selectionBounds {
    final elements = p.selectedElements;
    if (elements.isEmpty) return null;
    double left = double.infinity;
    double top = double.infinity;
    double right = double.negativeInfinity;
    double bottom = double.negativeInfinity;
    for (final e in elements) {
      final r = e.rect;
      left = math.min(left, r.left);
      top = math.min(top, r.top);
      right = math.max(right, r.right);
      bottom = math.max(bottom, r.bottom);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  ResizeHandle? _handleAt(Offset screenPoint) {
    final bounds = selectionBounds;
    if (bounds == null) return null;
    final r = toScreenRect(bounds);
    const radius = 11.0;
    final spots = <ResizeHandle, Offset>{
      ResizeHandle.topLeft: r.topLeft,
      ResizeHandle.topRight: r.topRight,
      ResizeHandle.bottomLeft: r.bottomLeft,
      ResizeHandle.bottomRight: r.bottomRight,
    };
    for (final entry in spots.entries) {
      if ((screenPoint - entry.value).distance <= radius) return entry.key;
    }
    return null;
  }

  /// Точка связи на стороне выбранного объекта (если он один).
  ({BoardElement element, ConnectorSide side, Offset point})? _anchorAt(
    Offset screenPoint,
  ) {
    if (p.tool != BoardTool.select || p.selectedIds.length != 1) return null;
    final element = p.selectedElements.single;
    for (final side in ConnectorSide.values) {
      final point = sideAnchorPoint(element, side);
      if ((toScreen(point) - screenPoint).distance <= 20) {
        return (element: element, side: side, point: point);
      }
    }
    return null;
  }

  BoardComment? _commentAt(Offset screenPoint) {
    final comments = board?.comments ?? <BoardComment>[];
    for (final comment in comments.reversed) {
      if (comment.resolved) continue;
      final point = toScreen(Offset(comment.x, comment.y));
      if ((point - screenPoint).distance <= 18) return comment;
    }
    return null;
  }

  LinkInfo? _firstSelectedLink() {
    for (final element in p.selectedElements) {
      final link = firstLink(elementText(element));
      if (link != null) return link;
    }
    return null;
  }

  // -------------------------------------------------------------------------
  // Жесты указателя
  // -------------------------------------------------------------------------
  void _onPointerDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.localPosition;
    _pointerKinds[event.pointer] = event.kind;
    _cursor = toBoard(event.localPosition);

    if (_pointers.length == 2) {
      _finishInteraction();
      final positions = _pointers.values.toList();
      _pinchDistance = (positions[0] - positions[1]).distance;
      _pinchMidpoint = (positions[0] + positions[1]) / 2;
      return;
    }
    if (_pointers.length > 2) return;

    _closeEditing();

    final screen = event.localPosition;
    if (p.tool == BoardTool.select) {
      final comment = _commentAt(screen);
      if (comment != null) {
        widget.onOpenComments();
        return;
      }
    }
    // Правая или средняя кнопка мыши — панорамирование.
    if ((event.buttons & kSecondaryButton) != 0 ||
        (event.buttons & kTertiaryButton) != 0 ||
        _spaceDown ||
        p.tool == BoardTool.pan) {
      _interaction = _Interaction(
        kind: _InteractionKind.pan,
        startBoard: _cursor,
        startScreen: screen,
      );
      return;
    }

    if (p.tool == BoardTool.select) {
      final anchor = _anchorAt(screen);
      if (anchor != null) {
        _interaction = _Interaction(
          kind: _InteractionKind.connector,
          startBoard: _cursor,
          startScreen: screen,
        )
          ..lineStart = anchor.point
          ..fromId = anchor.element.id
          ..fromSide = anchor.side;
        return;
      }
      final handle = _handleAt(screen);
      if (handle != null && p.selectedElements.isNotEmpty) {
        _interaction = _Interaction(
          kind: _InteractionKind.resize,
          startBoard: _cursor,
          startScreen: screen,
        )..handle = handle;
        _interaction!.startBounds = selectionBounds;
        _captureSnapshots();
        return;
      }
      final hit = hitTest(_cursor);
      if (hit != null) {
        if (HardwareKeyboard.instance.isShiftPressed) {
          p.toggleSelection(hit.id);
          return;
        }
        if (!p.selectedIds.contains(hit.id)) p.selectOnly(hit.id);
        _interaction = _Interaction(
          kind: _InteractionKind.move,
          startBoard: _cursor,
          startScreen: screen,
        );
        _captureSnapshots();
        return;
      }
      if (!HardwareKeyboard.instance.isControlPressed &&
          !HardwareKeyboard.instance.isMetaPressed) {
        p.clearSelection();
      }
      _interaction = _Interaction(
        kind: _InteractionKind.marquee,
        startBoard: _cursor,
        startScreen: screen,
      );
      _marquee = Rect.fromLTWH(_cursor.dx, _cursor.dy, 0, 0);
      return;
    }

    switch (p.tool) {
      case BoardTool.sticky:
        final preview = StickyElement(
          id: p.newId(),
          x: _cursor.dx,
          y: _cursor.dy,
          width: 1,
          height: 1,
          color: colorToInt(p.activeColor),
          text: '',
        );
        _startCreate(preview, screen);
        break;
      case BoardTool.shape:
        final preview = ShapeElement(
          id: p.newId(),
          x: _cursor.dx,
          y: _cursor.dy,
          width: 1,
          height: 1,
          shape: p.shapeKind,
          fillColor: colorToInt(p.activeColor),
          strokeColor: colorToInt(p.strokeColor),
        );
        _startCreate(preview, screen);
        break;
      case BoardTool.frame:
        final preview = FrameElement(
          id: p.newId(),
          x: _cursor.dx,
          y: _cursor.dy,
          width: 1,
          height: 1,
        );
        _startCreate(preview, screen);
        break;
      case BoardTool.text:
        final text = TextElement(
          id: p.newId(),
          x: _cursor.dx,
          y: _cursor.dy,
          width: 220,
          height: 60,
          fontSize: p.fontSize,
          color: colorToInt(p.strokeColor),
          text: '',
        );
        p.addElement(text);
        p.editingElementId = text.id;
        _beginEditing(text);
        p.setTool(BoardTool.select);
        break;
      case BoardTool.connector:
        final hit = hitTest(_cursor);
        final fromSide = hit == null ? null : nearestSide(hit, _cursor);
        final start =
            hit == null ? _cursor : sideAnchorPoint(hit, fromSide!);
        _interaction = _Interaction(
          kind: _InteractionKind.connector,
          startBoard: _cursor,
          startScreen: screen,
        )
          ..lineStart = start
          ..fromId = hit?.id
          ..fromSide = fromSide;
        break;
      case BoardTool.comment:
        _askComment(_cursor);
        p.setTool(BoardTool.select);
        break;
      case BoardTool.image:
        _pickImage(_cursor);
        p.setTool(BoardTool.select);
        break;
      case BoardTool.pan:
      case BoardTool.select:
        break;
    }
  }

  void _startCreate(BoardElement preview, Offset screen) {
    _interaction = _Interaction(
      kind: _InteractionKind.create,
      startBoard: _cursor,
      startScreen: screen,
    )..preview = preview;
  }

  void _captureSnapshots() {
    final interaction = _interaction;
    if (interaction == null) return;
    for (final e in p.selectedElements) {
      interaction.snapshots[e.id] = _Snapshot(
        e.x,
        e.y,
        e.width,
        e.height,
        e is LineElement ? e.start : null,
        e is LineElement ? e.end : null,
      );
    }
  }

  void _ensureHistory() {
    final i = _interaction;
    if (i != null && !i.historyPushed) {
      p.beginInteraction();
      i.historyPushed = true;
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    _pointers[event.pointer] = event.localPosition;
    _cursor = toBoard(event.localPosition);

    if (_pointers.length >= 2 && _pinchDistance != null && _pinchMidpoint != null) {
      final positions = _pointers.values.toList();
      final distance = (positions[0] - positions[1]).distance;
      final midpoint = (positions[0] + positions[1]) / 2;
      if (_pinchDistance! > 0) {
        final factor = distance / _pinchDistance!;
        _zoomAt(midpoint, factor);
      }
      setState(() => _pan = _pan + (midpoint - _pinchMidpoint!));
      _pinchDistance = distance;
      _pinchMidpoint = midpoint;
      return;
    }

    final i = _interaction;
    if (i == null) return;
    final delta = _cursor - i.startBoard;

    switch (i.kind) {
      case _InteractionKind.pan:
        setState(() => _pan = _pan + (event.localPosition - i.startScreen));
        i.startScreen = event.localPosition;
        break;

      case _InteractionKind.move:
        if (delta.distance == 0) return;
        _ensureHistory();
        for (final entry in i.snapshots.entries) {
          final e = p.elementById(entry.key);
          if (e == null || e.locked) continue;
          final s = entry.value;
          if (e is LineElement && s.start != null && s.end != null) {
            e.start = s.start! + delta;
            e.end = s.end! + delta;
            e.x = e.rect.left;
            e.y = e.rect.top;
            e.width = e.rect.width;
            e.height = e.rect.height;
          } else {
            e.x = s.x + delta.dx;
            e.y = s.y + delta.dy;
          }
        }
        p.syncConnections();
        setState(() {});
        break;

      case _InteractionKind.resize:
        if (i.startBounds == null || i.handle == null || delta.distance == 0) return;
        _ensureHistory();
        final r = i.startBounds!;
        double left = r.left;
        double top = r.top;
        double right = r.right;
        double bottom = r.bottom;
        switch (i.handle!) {
          case ResizeHandle.topLeft:
            left += delta.dx;
            top += delta.dy;
          case ResizeHandle.topRight:
            right += delta.dx;
            top += delta.dy;
          case ResizeHandle.bottomLeft:
            left += delta.dx;
            bottom += delta.dy;
          case ResizeHandle.bottomRight:
            right += delta.dx;
            bottom += delta.dy;
        }
        final newBounds = Rect.fromLTRB(
          math.min(left, right),
          math.min(top, bottom),
          math.max(left, right),
          math.max(top, bottom),
        );
        _applyResize(newBounds);
        p.syncConnections();
        setState(() {});
        break;

      case _InteractionKind.marquee:
        setState(() {
          _marquee = Rect.fromPoints(i.startBoard, _cursor);
        });
        break;

      case _InteractionKind.create:
        final preview = i.preview;
        if (preview == null) return;
        final rect = Rect.fromPoints(i.startBoard, _cursor);
        preview.setBounds(rect);
        setState(() {});
        break;

      case _InteractionKind.connector:
        setState(() {});
        break;
    }
  }

  void _applyResize(Rect newBounds) {
    final i = _interaction!;
    final old = i.startBounds!;
    final sx = old.width == 0 ? 1.0 : newBounds.width / old.width;
    final sy = old.height == 0 ? 1.0 : newBounds.height / old.height;
    for (final entry in i.snapshots.entries) {
      final e = p.elementById(entry.key);
      if (e == null || e.locked) continue;
      final s = entry.value;
      if (e is LineElement && s.start != null && s.end != null) {
        double mapX(double v) => newBounds.left + (v - old.left) * sx;
        double mapY(double v) => newBounds.top + (v - old.top) * sy;
        e.start = Offset(mapX(s.start!.dx), mapY(s.start!.dy));
        e.end = Offset(mapX(s.end!.dx), mapY(s.end!.dy));
        e.x = e.rect.left;
        e.y = e.rect.top;
        e.width = e.rect.width;
        e.height = e.rect.height;
      } else {
        e.x = newBounds.left + (s.x - old.left) * sx;
        e.y = newBounds.top + (s.y - old.top) * sy;
        e.width = math.max(1.0, s.w * sx);
        e.height = math.max(1.0, s.h * sy);
      }
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    _pointers.remove(event.pointer);
    _pointerKinds.remove(event.pointer);
    if (_pointers.length < 2) {
      _pinchDistance = null;
      _pinchMidpoint = null;
    }
    if (_pointers.isNotEmpty) return;

    final i = _interaction;
    if (i == null) return;

    switch (i.kind) {
      case _InteractionKind.marquee:
        final rect = _marquee;
        if (rect != null && rect.width > 2 && rect.height > 2) {
          final ids = board?.elements
                  .where((e) => e.visible && rect.contains(e.center))
                  .map((e) => e.id)
                  .toList() ??
              <String>[];
          p.selectedIds
            ..clear()
            ..addAll(ids);
          p.notifyChanged();
        }
        setState(() => _marquee = null);
        break;

      case _InteractionKind.create:
        final preview = i.preview;
        if (preview != null) {
          if (preview.width < 24 || preview.height < 24) {
            preview.setBounds(Rect.fromLTWH(
              i.startBoard.dx,
              i.startBoard.dy,
              preview is StickyElement ? 180 : 200,
              preview is StickyElement ? 180 : 130,
            ));
          }
          p.addElement(preview);
          if (preview is StickyElement || preview is ShapeElement || preview is FrameElement) {
            p.setTool(BoardTool.select);
          }
        }
        break;

      case _InteractionKind.connector:
        final target = hitTest(_cursor);
        final start = i.lineStart;
        if (start != null) {
          final linked = target != null && target.id != i.fromId;
          final toSide = linked ? nearestSide(target!, _cursor) : null;
          final end =
              linked ? sideAnchorPoint(target!, toSide!) : _cursor;
          // Слишком короткое перетаскивание игнорируем, иначе получается точка.
          if ((end - start).distance > 6) {
            p.addElement(LineElement(
              id: p.newId(),
              start: start,
              end: end,
              color: colorToInt(p.strokeColor),
              strokeWidth: 3,
              endArrow: p.connectorArrow,
              fromId: i.fromId,
              toId: linked ? target!.id : null,
              fromSide: i.fromSide,
              toSide: toSide,
            ));
          }
        }
        break;

      case _InteractionKind.move:
      case _InteractionKind.resize:
        if (i.historyPushed) p.endInteraction();
        break;

      case _InteractionKind.pan:
        break;
    }
    _interaction = null;
    setState(() {});
  }

  void _finishInteraction() {
    final i = _interaction;
    if (i == null) return;
    if ((i.kind == _InteractionKind.move || i.kind == _InteractionKind.resize) && i.historyPushed) {
      p.endInteraction();
    }
    if (i.kind == _InteractionKind.create) {
      final preview = i.preview;
      if (preview != null && preview.width > 24 && preview.height > 24) {
        p.addElement(preview);
      }
    }
    _interaction = null;
    _marquee = null;
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final ctrl = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (ctrl) {
      _zoomAt(event.localPosition, event.scrollDelta.dy > 0 ? 0.9 : 1.1);
    } else {
      setState(() {
        _pan = _pan - event.scrollDelta;
      });
    }
  }

  void _detectDoubleTap(Offset position) {
    // Нажатие на комментарий не должно открывать редактор объекта под ним.
    if (_commentAt(position) != null) return;
    final now = DateTime.now();
    if (now.difference(_lastTapTime).inMilliseconds < 320 &&
        (position - _lastTapPosition).distance < 12) {
      _lastTapTime = DateTime.fromMillisecondsSinceEpoch(0);
      _startEditingAt(position);
      return;
    }
    _lastTapTime = now;
    _lastTapPosition = position;
  }

  void _startEditingAt(Offset screen) {
    final hit = hitTest(toBoard(screen));
    if (hit == null) return;
    if (hit is! StickyElement && hit is! TextElement && hit is! ShapeElement) return;
    p.selectOnly(hit.id);
    p.beginInteraction();
    p.editingElementId = hit.id;
    _beginEditing(hit);
  }

  void _beginEditing(BoardElement element) {
    String text = '';
    if (element is StickyElement) text = element.text;
    if (element is TextElement) text = element.text;
    if (element is ShapeElement) text = element.text;
    _editController.text = text;
    _editFocus.requestFocus();
    setState(() {});
  }

  void _applyEditedText(String text) {
    final id = p.editingElementId;
    if (id == null) return;
    final e = p.elementById(id);
    if (e is StickyElement) e.text = text;
    if (e is TextElement) e.text = text;
    if (e is ShapeElement) e.text = text;
    setState(() {});
  }

  void _closeEditing() {
    if (p.editingElementId == null) return;
    p.editingElementId = null;
    p.endInteraction();
    _editFocus.unfocus();
    setState(() {});
  }

  Future<void> _askComment(Offset position) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Новый комментарий'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Введите комментарий…'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Добавить'),
          ),
        ],
      ),
    );
    if (result != null) {
      p.addComment(position: position, text: result);
      p.setCommentsVisible(true);
    }
  }

  Future<void> _pickImage(Offset position) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
      withData: true,
    );
    final file = result?.files.single;
    if (file == null) return;
    var bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await PlatformFileReader.readBytes(file.path!);
    }
    if (bytes == null || bytes.isEmpty) return;
    final name = file.name.toLowerCase();
    final mime = name.endsWith('.png')
        ? 'image/png'
        : name.endsWith('.gif')
            ? 'image/gif'
            : name.endsWith('.webp')
                ? 'image/webp'
                : name.endsWith('.bmp')
                    ? 'image/bmp'
                    : 'image/jpeg';
    p.addElement(ImageElement(
      id: p.newId(),
      base64: base64Encode(bytes),
      x: position.dx - 140,
      y: position.dy - 100,
      width: 280,
      height: 200,
      mime: mime,
      name: file.name,
    ));
  }

  bool _onKeyEvent(KeyEvent event) {
    if (p.editingElementId != null) return false;
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.space) {
        _spaceDown = true;
        return true;
      }
      final ctrl = HardwareKeyboard.instance.isControlPressed ||
          HardwareKeyboard.instance.isMetaPressed;
      if (event.logicalKey == LogicalKeyboardKey.delete ||
          event.logicalKey == LogicalKeyboardKey.backspace) {
        p.deleteSelected();
        return true;
      }
      if (ctrl && event.logicalKey == LogicalKeyboardKey.keyZ) {
        if (HardwareKeyboard.instance.isShiftPressed) {
          p.redo();
        } else {
          p.undo();
        }
        return true;
      }
      if (ctrl && event.logicalKey == LogicalKeyboardKey.keyY) {
        p.redo();
        return true;
      }
      if (ctrl && event.logicalKey == LogicalKeyboardKey.keyD) {
        p.duplicateSelected();
        return true;
      }
      if (ctrl && event.logicalKey == LogicalKeyboardKey.keyA) {
        p.selectAll();
        return true;
      }
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        p.clearSelection();
        return true;
      }
    }
    if (event is KeyUpEvent && event.logicalKey == LogicalKeyboardKey.space) {
      _spaceDown = false;
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final b = board;
    if (b == null) return const SizedBox.expand();

    final selectedLink = p.editingElementId == null &&
            p.tool == BoardTool.select
        ? _firstSelectedLink()
        : null;
    final bounds = selectionBounds;

    final cursor = _spaceDown || p.tool == BoardTool.pan
        ? SystemMouseCursors.grab
        : p.tool == BoardTool.select
            ? SystemMouseCursors.basic
            : SystemMouseCursors.precise;

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) => _onKeyEvent(event) ? KeyEventResult.handled : KeyEventResult.ignored,
      child: MouseRegion(
        cursor: cursor,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerUp,
          onPointerCancel: (event) {
            _pointers.remove(event.pointer);
            _finishInteraction();
            setState(() {});
          },
          onPointerSignal: _onPointerSignal,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => _detectDoubleTap(details.globalPosition - _canvasOffset(context)),
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: CustomPaint(
                    painter: _GridPainter(
                      color: intToColor(b.settings.background),
                      showGrid: b.settings.showGrid,
                      gridSize: b.settings.gridSize,
                      pan: _pan,
                      zoom: _zoom,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Transform(
                    transform: Matrix4.translationValues(
                      _pan.dx - kOrigin * _zoom,
                      _pan.dy - kOrigin * _zoom,
                      0,
                    )..scale(_zoom, _zoom, 1.0),
                    alignment: Alignment.topLeft,
                    child: OverflowBox(
                      alignment: Alignment.topLeft,
                      minWidth: kOrigin * 2,
                      maxWidth: kOrigin * 2,
                      minHeight: kOrigin * 2,
                      maxHeight: kOrigin * 2,
                      child: SizedBox(
                        width: kOrigin * 2,
                        height: kOrigin * 2,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            for (final e in b.sortedElements)
                              _positionedElement(e),
                            if (_interaction?.preview != null)
                              _positionedElement(_interaction!.preview!, preview: true),
                            if (_interaction?.kind == _InteractionKind.connector &&
                                _interaction!.lineStart != null)
                              _positionedElement(
                                LineElement(
                                  id: '__preview',
                                  start: _interaction!.lineStart!,
                                  end: _cursor,
                                  color: colorToInt(p.strokeColor),
                                  endArrow: p.connectorArrow,
                                ),
                                preview: true,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _OverlayPainter(
                        selection: selectionBounds == null ? null : toScreenRect(selectionBounds!),
                        anchors: p.tool == BoardTool.select &&
                                p.selectedIds.length == 1 &&
                                selectionBounds != null
                            ? toScreenRect(selectionBounds!)
                            : null,
                        marquee: _marquee == null ? null : toScreenRect(_marquee!),
                        comments: b.comments,
                        toScreen: toScreen,
                      ),
                    ),
                  ),
                ),
                if (selectedLink != null && bounds != null)
                  _linkChip(selectedLink, toScreenRect(bounds)),
                if (p.editingElementId != null) _editingOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Offset _canvasOffset(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    return box?.localToGlobal(Offset.zero) ?? Offset.zero;
  }

  Widget _positionedElement(BoardElement e, {bool preview = false}) {
    final isLine = e is LineElement;
    final left = (isLine ? e.rect.left - 2 : e.x) + kOrigin;
    final top = (isLine ? e.rect.top - 2 : e.y) + kOrigin;
    final width = isLine ? e.rect.width + 4 : e.width;
    final height = isLine ? e.rect.height + 4 : e.height;
    return Positioned(
      key: ValueKey(e.id),
      left: left,
      top: top,
      width: width,
      height: height,
      child: IgnorePointer(
        child: Opacity(
          opacity: preview ? 0.75 : 1.0,
          child: ElementView(element: e, selected: p.selectedIds.contains(e.id) || preview),
        ),
      ),
    );
  }

  Widget _linkChip(LinkInfo link, Rect rect) {
    const width = 230.0;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final left = rect.left
        .clamp(8.0, math.max(8.0, screenWidth - width - 8))
        .toDouble();
    var top = rect.top - 44;
    if (top < 8) top = rect.top + 8;
    return Positioned(
      left: left,
      top: top,
      width: width,
      child: LinkPreview(link: link, compact: true),
    );
  }

  Widget _editingOverlay() {
    final element = p.elementById(p.editingElementId!);
    if (element == null) return const SizedBox.shrink();
    final screen = toScreenRect(element.rect);
    final fontSize = element is StickyElement
        ? element.fontSize
        : element is TextElement
            ? element.fontSize
            : element is ShapeElement
                ? element.fontSize
                : 16.0;
    return Positioned(
      left: screen.left.clamp(0.0, 4000.0).toDouble(),
      top: screen.top.clamp(0.0, 4000.0).toDouble(),
      width: math.max(120.0, screen.width),
      height: math.max(48.0, screen.height),
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.96),
            border: Border.all(color: const Color(0xFF4262F5), width: 2),
            borderRadius: BorderRadius.circular(4),
          ),
          padding: const EdgeInsets.all(8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _editController,
                  focusNode: _editFocus,
                  autofocus: true,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  style: TextStyle(fontSize: fontSize * _zoom, color: Colors.black87),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: _applyEditedText,
                  onSubmitted: (_) => _closeEditing(),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.check_circle, color: Color(0xFF4262F5)),
                tooltip: 'Готово',
                onPressed: _closeEditing,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PlatformFileReader {
  static Future<Uint8List?> readBytes(String path) async {
    try {
      return await io.File(path).readAsBytes();
    } catch (_) {
      return null;
    }
  }
}

class _GridPainter extends CustomPainter {
  final Color color;
  final bool showGrid;
  final double gridSize;
  final Offset pan;
  final double zoom;

  const _GridPainter({
    required this.color,
    required this.showGrid,
    required this.gridSize,
    required this.pan,
    required this.zoom,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    if (!showGrid) return;
    final step = gridSize * zoom;
    if (step < 6) return;
    final paint = Paint()
      ..color = Colors.grey.withOpacity(0.22)
      ..strokeWidth = 1;
    double x = pan.dx % step;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      x += step;
    }
    double y = pan.dy % step;
    while (y < size.height) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      y += step;
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) =>
      old.color != color ||
      old.showGrid != showGrid ||
      old.gridSize != gridSize ||
      old.pan != pan ||
      old.zoom != zoom;
}

class _OverlayPainter extends CustomPainter {
  final Rect? selection;
  final Rect? anchors;
  final Rect? marquee;
  final List<BoardComment> comments;
  final Offset Function(Offset) toScreen;

  const _OverlayPainter({
    required this.selection,
    required this.anchors,
    required this.marquee,
    required this.comments,
    required this.toScreen,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (marquee != null) {
      canvas.drawRect(
        marquee!,
        Paint()
          ..color = const Color(0x334262F5)
          ..style = PaintingStyle.fill,
      );
      canvas.drawRect(
        marquee!,
        Paint()
          ..color = const Color(0xFF4262F5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    if (selection != null) {
      final r = selection!;
      canvas.drawRect(
        r,
        Paint()
          ..color = const Color(0xFF4262F5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      const handleSize = 9.0;
      for (final corner in <Offset>[r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
        canvas.drawRect(
          Rect.fromCenter(center: corner, width: handleSize, height: handleSize),
          Paint()..color = Colors.white,
        );
        canvas.drawRect(
          Rect.fromCenter(center: corner, width: handleSize, height: handleSize),
          Paint()
            ..color = const Color(0xFF4262F5)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }

      // Точки для быстрого создания связей: по одной на каждой стороне.
      if (anchors != null) {
        final points = <Offset>[
          Offset(anchors!.center.dx, anchors!.top),
          Offset(anchors!.right, anchors!.center.dy),
          Offset(anchors!.center.dx, anchors!.bottom),
          Offset(anchors!.left, anchors!.center.dy),
        ];
        final fill = Paint()..color = Colors.white;
        final border = Paint()
          ..color = const Color(0xFF4262F5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        final dot = Paint()..color = const Color(0xFF4262F5);
        for (final point in points) {
          canvas.drawCircle(point, 8, fill);
          canvas.drawCircle(point, 8, border);
          canvas.drawCircle(point, 3, dot);
        }
      }
    }

    var index = 0;
    for (final comment in comments) {
      index++;
      if (comment.resolved) continue;
      final pos = toScreen(Offset(comment.x, comment.y));
      canvas.drawCircle(
        pos,
        13,
        Paint()..color = intToColor(comment.color),
      );
      canvas.drawCircle(
        pos,
        13,
        Paint()
          ..color = Colors.black26
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      final painter = TextPainter(
        text: TextSpan(
          text: '$index',
          style: const TextStyle(color: Colors.black87, fontSize: 12, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, pos - Offset(painter.width / 2, painter.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _OverlayPainter old) => true;
}
