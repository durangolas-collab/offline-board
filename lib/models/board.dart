import 'board_element.dart';

class BoardSettings {
  int background;
  bool showGrid;
  double gridSize;

  BoardSettings({
    this.background = 0xFFFFFFFF,
    this.showGrid = true,
    this.gridSize = 20,
  });

  BoardSettings copy() => BoardSettings(
        background: background,
        showGrid: showGrid,
        gridSize: gridSize,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'background': background,
        'showGrid': showGrid,
        'gridSize': gridSize,
      };

  factory BoardSettings.fromJson(Map<String, dynamic> j) => BoardSettings(
        background: (j['background'] as num?)?.toInt() ?? 0xFFFFFFFF,
        showGrid: j['showGrid'] as bool? ?? true,
        gridSize: (j['gridSize'] as num?)?.toDouble() ?? 20,
      );
}

class BoardGroup {
  String id;
  String name;
  List<String> elementIds;

  BoardGroup({
    required this.id,
    this.name = 'Группа',
    List<String>? elementIds,
  }) : elementIds = elementIds ?? <String>[];

  BoardGroup copy() => BoardGroup(
        id: id,
        name: name,
        elementIds: List<String>.from(elementIds),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'elementIds': elementIds,
      };

  factory BoardGroup.fromJson(Map<String, dynamic> j) => BoardGroup(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? 'Группа',
        elementIds: (j['elementIds'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            <String>[],
      );
}

class BoardComment {
  String id;
  double x;
  double y;
  String text;
  String author;
  int color;
  bool resolved;
  DateTime createdAt;
  String? elementId;

  BoardComment({
    required this.id,
    required this.x,
    required this.y,
    this.text = '',
    this.author = 'Вы',
    this.color = 0xFFFFE566,
    this.resolved = false,
    DateTime? createdAt,
    this.elementId,
  }) : createdAt = createdAt ?? DateTime.now();

  BoardComment copy() => BoardComment(
        id: id,
        x: x,
        y: y,
        text: text,
        author: author,
        color: color,
        resolved: resolved,
        createdAt: createdAt,
        elementId: elementId,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'x': x,
        'y': y,
        'text': text,
        'author': author,
        'color': color,
        'resolved': resolved,
        'createdAt': createdAt.toIso8601String(),
        'elementId': elementId,
      };

  factory BoardComment.fromJson(Map<String, dynamic> j) => BoardComment(
        id: j['id'] as String? ?? '',
        x: (j['x'] as num?)?.toDouble() ?? 0,
        y: (j['y'] as num?)?.toDouble() ?? 0,
        text: j['text'] as String? ?? '',
        author: j['author'] as String? ?? 'Вы',
        color: (j['color'] as num?)?.toInt() ?? 0xFFFFE566,
        resolved: j['resolved'] as bool? ?? false,
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
        elementId: j['elementId'] as String?,
      );
}

class Board {
  static const String fileVersion = '1.0';

  String id;
  String name;
  String version;
  DateTime createdAt;
  DateTime updatedAt;
  BoardSettings settings;
  List<BoardElement> elements;
  List<BoardComment> comments;
  List<BoardGroup> groups;

  Board({
    required this.id,
    required this.name,
    this.version = fileVersion,
    DateTime? createdAt,
    DateTime? updatedAt,
    BoardSettings? settings,
    List<BoardElement>? elements,
    List<BoardComment>? comments,
    List<BoardGroup>? groups,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now(),
        settings = settings ?? BoardSettings(),
        elements = elements ?? <BoardElement>[],
        comments = comments ?? <BoardComment>[],
        groups = groups ?? <BoardGroup>[];

  Board copy() => Board(
        id: id,
        name: name,
        version: version,
        createdAt: createdAt,
        updatedAt: updatedAt,
        settings: settings.copy(),
        elements: elements.map((e) => e.copy()).toList(),
        comments: comments.map((c) => c.copy()).toList(),
        groups: groups.map((g) => g.copy()).toList(),
      );

  int get nextZ => elements.isEmpty
      ? 1
      : elements.map((e) => e.z).reduce((a, b) => a > b ? a : b) + 1;

  List<BoardElement> get sortedElements =>
      List<BoardElement>.from(elements)..sort((a, b) => a.z.compareTo(b.z));

  void touch() => updatedAt = DateTime.now();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'app': 'offline_board',
        'version': version,
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'settings': settings.toJson(),
        'elements': elements.map((e) => e.toJson()).toList(),
        'comments': comments.map((c) => c.toJson()).toList(),
        'groups': groups.map((g) => g.toJson()).toList(),
      };

  factory Board.fromJson(Map<String, dynamic> j) {
    final elements = (j['elements'] as List<dynamic>? ?? <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(elementFromJson)
        .toList();
    // Резервный путь: если JSON пришёл как List<Map<dynamic,dynamic>>.
    if (elements.isEmpty && (j['elements'] as List<dynamic>? ?? []).isNotEmpty) {
      for (final raw in (j['elements'] as List<dynamic>)) {
        if (raw is Map) {
          elements.add(elementFromJson(Map<String, dynamic>.from(raw)));
        }
      }
    }
    return Board(
      id: j['id'] as String? ?? '',
      name: j['name'] as String? ?? 'Без названия',
      version: (j['version'] as String?) ?? fileVersion,
      createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? '') ?? DateTime.now(),
      settings: j['settings'] is Map
          ? BoardSettings.fromJson(Map<String, dynamic>.from(j['settings'] as Map))
          : BoardSettings(),
      elements: elements,
      comments: (j['comments'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((c) => BoardComment.fromJson(Map<String, dynamic>.from(c)))
          .toList(),
      groups: (j['groups'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map>()
          .map((g) => BoardGroup.fromJson(Map<String, dynamic>.from(g)))
          .toList(),
    );
  }
}
