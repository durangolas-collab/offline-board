import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/board.dart';
import '../models/board_element.dart';
import '../models/enums.dart';
import '../services/board_file.dart';

class BoardProvider extends ChangeNotifier {
  final Uuid _uuid = const Uuid();

  Board? _board;
  Board? get board => _board;
  bool get hasBoard => _board != null;

  final Set<String> selectedIds = <String>{};

  BoardTool _tool = BoardTool.select;
  BoardTool get tool => _tool;
  ShapeKind _shapeKind = ShapeKind.rectangle;
  ShapeKind get shapeKind => _shapeKind;

  Color _activeColor = const Color(0xFFFFE566);
  Color get activeColor => _activeColor;
  Color _strokeColor = const Color(0xFF2B2E3A);
  Color get strokeColor => _strokeColor;
  double _fontSize = 20;
  double get fontSize => _fontSize;
  bool _connectorArrow = true;
  bool get connectorArrow => _connectorArrow;

  bool _showLayers = false;
  bool get showLayers => _showLayers;
  bool _showComments = false;
  bool get showComments => _showComments;
  bool _showProperties = false;
  bool get showProperties => _showProperties;

  String? editingElementId;
  bool _isSaved = true;
  bool get isSaved => _isSaved;

  Timer? _saveTimer;

  final List<Board> _undoStack = <Board>[];
  final List<Board> _redoStack = <Board>[];
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  String newId() => _uuid.v4();

  void openBoard(Board value) {
    _board = value;
    selectedIds.clear();
    _undoStack.clear();
    _redoStack.clear();
    editingElementId = null;
    _isSaved = true;
    notifyListeners();
  }

  void closeBoard() {
    _saveTimer?.cancel();
    _board = null;
    selectedIds.clear();
    editingElementId = null;
    notifyListeners();
  }

  void setTool(BoardTool value) {
    _tool = value;
    editingElementId = null;
    if (value != BoardTool.select) selectedIds.clear();
    notifyListeners();
  }

  void setShapeKind(ShapeKind value) {
    _shapeKind = value;
    _tool = BoardTool.shape;
    notifyListeners();
  }

  void setActiveColor(Color value) {
    _activeColor = value;
    notifyListeners();
  }

  void setStrokeColor(Color value) {
    _strokeColor = value;
    notifyListeners();
  }

  void setFontSize(double value) {
    _fontSize = value;
    notifyListeners();
  }

  void setConnectorArrow(bool value) {
    _connectorArrow = value;
    notifyListeners();
  }

  void toggleLayers() {
    _showLayers = !_showLayers;
    if (_showLayers) {
      _showComments = false;
      _showProperties = false;
    }
    notifyListeners();
  }

  void toggleComments() {
    _showComments = !_showComments;
    if (_showComments) {
      _showLayers = false;
      _showProperties = false;
    }
    notifyListeners();
  }

  void toggleProperties() {
    _showProperties = !_showProperties;
    if (_showProperties) {
      _showLayers = false;
      _showComments = false;
    }
    notifyListeners();
  }

  void setPropertiesVisible(bool value) {
    if (_showProperties == value) return;
    _showProperties = value;
    if (value) {
      _showLayers = false;
      _showComments = false;
    }
    notifyListeners();
  }

  void setCommentsVisible(bool value) {
    if (_showComments == value) return;
    _showComments = value;
    if (value) {
      _showLayers = false;
      _showProperties = false;
    }
    notifyListeners();
  }

  void closeProperties() {
    if (!_showProperties) return;
    _showProperties = false;
    notifyListeners();
  }

  /// Закрывает любую открытую боковую панель.
  void closePanels() {
    if (!_showLayers && !_showComments && !_showProperties) return;
    _showLayers = false;
    _showComments = false;
    _showProperties = false;
    notifyListeners();
  }

  // -------------------------------------------------------------------------
  // История изменений
  // -------------------------------------------------------------------------
  void _pushHistory() {
    final b = _board;
    if (b == null) return;
    _undoStack.add(b.copy());
    if (_undoStack.length > 50) _undoStack.removeAt(0);
    _redoStack.clear();
    _isSaved = false;
  }

  /// Начало жеста прямого редактирования (перемещение/ресайз/ввод текста):
  /// сохраняем состояние один раз, чтобы вся операция отменялась одним шагом.
  void beginInteraction() => _pushHistory();

  /// Завершение жеста прямого редактирования.
  void endInteraction() {
    _board?.touch();
    notifyListeners();
    scheduleSave();
  }

  void notifyChanged() => notifyListeners();

  void undo() {
    if (_undoStack.isEmpty || _board == null) return;
    _redoStack.add(_board!.copy());
    _board = _undoStack.removeLast();
    _cleanSelection();
    _isSaved = false;
    notifyListeners();
    scheduleSave();
  }

  void redo() {
    if (_redoStack.isEmpty || _board == null) return;
    _undoStack.add(_board!.copy());
    _board = _redoStack.removeLast();
    _cleanSelection();
    _isSaved = false;
    notifyListeners();
    scheduleSave();
  }

  void _cleanSelection() {
    final ids = _board?.elements.map((e) => e.id).toSet() ?? <String>{};
    selectedIds.removeWhere((id) => !ids.contains(id));
    if (editingElementId != null && !ids.contains(editingElementId)) {
      editingElementId = null;
    }
  }

  // -------------------------------------------------------------------------
  // Выделение
  // -------------------------------------------------------------------------
  BoardElement? elementById(String id) {
    for (final e in _board?.elements ?? <BoardElement>[]) {
      if (e.id == id) return e;
    }
    return null;
  }

  List<BoardElement> get selectedElements => (_board?.elements ?? <BoardElement>[])
      .where((e) => selectedIds.contains(e.id))
      .toList();

  void selectOnly(String? id) {
    selectedIds
      ..clear()
      ..addAll(id == null ? <String>[] : <String>[id]);
    notifyListeners();
  }

  void toggleSelection(String id) {
    if (!selectedIds.remove(id)) selectedIds.add(id);
    notifyListeners();
  }

  void clearSelection() {
    if (selectedIds.isEmpty) return;
    selectedIds.clear();
    editingElementId = null;
    notifyListeners();
  }

  void selectAll() {
    selectedIds
      ..clear()
      ..addAll((_board?.elements ?? <BoardElement>[]).where((e) => e.visible).map((e) => e.id));
    notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Элементы
  // -------------------------------------------------------------------------
  void addElement(BoardElement element, {bool select = true}) {
    addElements(<BoardElement>[element], select: select);
  }

  void addElements(List<BoardElement> elements, {bool select = true}) {
    final b = _board;
    if (b == null || elements.isEmpty) return;
    _pushHistory();
    for (final e in elements) {
      if (e.z <= 0) e.z = b.nextZ + e.z;
      b.elements.add(e);
    }
    b.touch();
    if (select) {
      selectedIds
        ..clear()
        ..addAll(elements.map((e) => e.id));
    }
    notifyListeners();
    scheduleSave();
  }

  void mutateSelected(void Function(BoardElement element) update) {
    final targets = selectedElements;
    if (targets.isEmpty) return;
    _pushHistory();
    for (final e in targets) {
      if (e.locked) continue;
      update(e);
    }
    _board?.touch();
    notifyListeners();
    scheduleSave();
  }

  void moveSelectedBy(double dx, double dy) {
    if (dx == 0 && dy == 0) return;
    mutateSelected((e) => e.moveBy(dx, dy));
  }

  /// Масштабирование выделения как единого целого.
  void setSelectedBounds(Rect newBounds) {
    final targets = selectedElements.where((e) => !e.locked).toList();
    if (targets.isEmpty) return;
    double left = double.infinity;
    double top = double.infinity;
    double right = double.negativeInfinity;
    double bottom = double.negativeInfinity;
    for (final e in targets) {
      final r = e.rect;
      left = math.min(left, r.left);
      top = math.min(top, r.top);
      right = math.max(right, r.right);
      bottom = math.max(bottom, r.bottom);
    }
    final old = Rect.fromLTRB(left, top, right, bottom);
    if (old.width <= 0 || old.height <= 0) return;
    _pushHistory();
    for (final e in targets) {
      final r = e.rect;
      final left = newBounds.left + (r.left - old.left) / old.width * newBounds.width;
      final top = newBounds.top + (r.top - old.top) / old.height * newBounds.height;
      final right = newBounds.left + (r.right - old.left) / old.width * newBounds.width;
      final bottom = newBounds.top + (r.bottom - old.top) / old.height * newBounds.height;
      e.setBounds(Rect.fromLTRB(left, top, right, bottom));
    }
    _board?.touch();
    notifyListeners();
    scheduleSave();
  }

  void setElementVisible(String id, bool value) {
    final e = elementById(id);
    if (e == null || e.visible == value) return;
    _pushHistory();
    e.visible = value;
    _board?.touch();
    notifyListeners();
    scheduleSave();
  }

  void setElementLocked(String id, bool value) {
    final e = elementById(id);
    if (e == null || e.locked == value) return;
    _pushHistory();
    e.locked = value;
    _board?.touch();
    notifyListeners();
    scheduleSave();
  }

  /// Удаляет выбранные объекты и связи, которые были к ним прикреплены.
  void deleteSelected() {
    final b = _board;
    if (b == null || selectedIds.isEmpty) return;
    _pushHistory();
    final removed = <String>{...selectedIds};
    for (final e in b.elements) {
      if (e is LineElement) {
        final attached = (e.fromId != null && selectedIds.contains(e.fromId)) ||
            (e.toId != null && selectedIds.contains(e.toId));
        if (attached) removed.add(e.id);
      }
    }
    b.elements.removeWhere((e) => removed.contains(e.id));
    for (final g in b.groups) {
      g.elementIds.removeWhere(removed.contains);
    }
    b.groups.removeWhere((g) => g.elementIds.isEmpty);
    b.comments.removeWhere((c) => c.elementId != null && removed.contains(c.elementId));
    selectedIds.clear();
    editingElementId = null;
    b.touch();
    notifyListeners();
    scheduleSave();
  }

  void duplicateSelected() {
    final b = _board;
    final targets = selectedElements;
    if (b == null || targets.isEmpty) return;
    final copies = <BoardElement>[];
    for (final e in targets) {
      final copy = e.copy()
        ..id = newId()
        ..x += 24
        ..y += 24
        ..z = b.nextZ + copies.length;
      if (copy is LineElement) {
        copy.start = copy.start.translate(24, 24);
        copy.end = copy.end.translate(24, 24);
      }
      copies.add(copy);
    }
    addElements(copies);
  }

  void reorderSelected(ReorderDirection direction) {
    final b = _board;
    final targets = selectedElements;
    if (b == null || targets.isEmpty) return;
    _pushHistory();
    final sorted = List<BoardElement>.from(b.elements)..sort((a, c) => a.z.compareTo(c.z));
    final ids = selectedIds;
    switch (direction) {
      case ReorderDirection.front:
        var z = b.nextZ;
        for (final e in sorted.where((e) => ids.contains(e.id))) {
          e.z = z++;
        }
        break;
      case ReorderDirection.back:
        var z = sorted.where((e) => !ids.contains(e.id)).length == 0
            ? 1
            : sorted.firstWhere((e) => !ids.contains(e.id)).z - targets.length;
        if (z < 1) z = 1;
        for (final e in sorted.reversed.where((e) => ids.contains(e.id))) {
          e.z = z++;
        }
        break;
      case ReorderDirection.forward:
        for (final e in sorted.reversed) {
          if (!ids.contains(e.id)) continue;
          final higher = sorted.where((c) => c.z > e.z && !ids.contains(c.id)).toList();
          if (higher.isEmpty) continue;
          final nextZ = higher.first.z;
          final swap = b.elements.where((c) => c.z == nextZ && !ids.contains(c.id)).toList();
          final oldZ = e.z;
          e.z = nextZ;
          for (final s in swap) {
            s.z = oldZ;
          }
        }
        break;
      case ReorderDirection.backward:
        for (final e in sorted) {
          if (!ids.contains(e.id)) continue;
          final lower = sorted.where((c) => c.z < e.z && !ids.contains(c.id)).toList();
          if (lower.isEmpty) continue;
          final prevZ = lower.last.z;
          final swap = b.elements.where((c) => c.z == prevZ && !ids.contains(c.id)).toList();
          final oldZ = e.z;
          e.z = prevZ;
          for (final s in swap) {
            s.z = oldZ;
          }
        }
        break;
    }
    b.touch();
    notifyListeners();
    scheduleSave();
  }

  void groupSelected() {
    final b = _board;
    if (b == null || selectedIds.length < 2) return;
    _pushHistory();
    final group = BoardGroup(
      id: newId(),
      name: 'Группа ${b.groups.length + 1}',
      elementIds: selectedIds.toList(),
    );
    for (final e in selectedElements) {
      e.groupId = group.id;
    }
    b.groups.add(group);
    b.touch();
    notifyListeners();
    scheduleSave();
  }

  void ungroupSelected() {
    final b = _board;
    if (b == null || selectedIds.isEmpty) return;
    final groupIds = selectedElements.map((e) => e.groupId).whereType<String>().toSet();
    if (groupIds.isEmpty) return;
    _pushHistory();
    for (final e in b.elements) {
      if (e.groupId != null && groupIds.contains(e.groupId)) e.groupId = null;
    }
    b.groups.removeWhere((g) => groupIds.contains(g.id));
    b.touch();
    notifyListeners();
    scheduleSave();
  }

  bool isElementInSelectedGroup(String id) {
    final e = elementById(id);
    if (e?.groupId == null) return false;
    return selectedIds.any((sid) => elementById(sid)?.groupId == e!.groupId);
  }

  // -------------------------------------------------------------------------
  // Комментарии
  // -------------------------------------------------------------------------
  void addComment({required Offset position, required String text, String? elementId}) {
    final b = _board;
    if (b == null || text.trim().isEmpty) return;
    _pushHistory();
    b.comments.add(BoardComment(
      id: newId(),
      x: position.dx,
      y: position.dy,
      text: text.trim(),
      elementId: elementId,
    ));
    b.touch();
    notifyListeners();
    scheduleSave();
  }

  void toggleComment(String id) {
    final b = _board;
    if (b == null) return;
    final comment = b.comments.firstWhere((c) => c.id == id, orElse: () => BoardComment(id: '', x: 0, y: 0));
    if (comment.id.isEmpty) return;
    _pushHistory();
    comment.resolved = !comment.resolved;
    b.touch();
    notifyListeners();
    scheduleSave();
  }

  void deleteComment(String id) {
    final b = _board;
    if (b == null) return;
    _pushHistory();
    b.comments.removeWhere((c) => c.id == id);
    b.touch();
    notifyListeners();
    scheduleSave();
  }

  void renameBoard(String name) {
    final b = _board;
    if (b == null || name.trim().isEmpty || b.name == name.trim()) return;
    _pushHistory();
    b.name = name.trim();
    b.touch();
    notifyListeners();
    scheduleSave();
  }

  void setBackground(Color color) {
    final b = _board;
    if (b == null) return;
    _pushHistory();
    b.settings.background = colorToIntSafe(color);
    b.touch();
    notifyListeners();
    scheduleSave();
  }

  void setShowGrid(bool value) {
    final b = _board;
    if (b == null) return;
    _pushHistory();
    b.settings.showGrid = value;
    notifyListeners();
    scheduleSave();
  }

  static int colorToIntSafe(Color c) => c.toARGB32();

  // -------------------------------------------------------------------------
  // Связи
  // -------------------------------------------------------------------------

  /// Притягивает концы прикреплённых связей к сторонам объектов.
  void syncConnections() {
    final b = _board;
    if (b == null) return;
    final byId = <String, BoardElement>{for (final e in b.elements) e.id: e};
    for (final e in b.elements) {
      if (e is! LineElement) continue;
      final source = e.fromId == null ? null : byId[e.fromId];
      final target = e.toId == null ? null : byId[e.toId];
      if (source != null) {
        e.fromSide ??= nearestSide(source, e.start);
        final point = sideAnchorPoint(source, e.fromSide!);
        if (e.start != point) e.start = point;
      }
      if (target != null) {
        e.toSide ??= nearestSide(target, e.end);
        final point = sideAnchorPoint(target, e.toSide!);
        if (e.end != point) e.end = point;
      }
      if (source != null || target != null) {
        final r = e.rect;
        e.x = r.left;
        e.y = r.top;
        e.width = r.width;
        e.height = r.height;
      }
    }
  }

  @override
  void notifyListeners() {
    syncConnections();
    super.notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Сохранение
  // -------------------------------------------------------------------------
  void scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), () => save());
  }

  Future<void> save() async {
    final b = _board;
    if (b == null) return;
    _saveTimer?.cancel();
    await BoardFile.saveToAppStorage(b);
    _isSaved = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }
}

enum ReorderDirection { front, back, forward, backward }
