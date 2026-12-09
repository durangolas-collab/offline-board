import 'package:flutter/material.dart';

enum BoardTool { select, pan, sticky, shape, text, connector, frame, comment, image }

enum ShapeKind { rectangle, ellipse, triangle, diamond }

/// Сторона объекта, к которой крепится связь.
enum ConnectorSide { top, right, bottom, left }

enum ResizeHandle {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
}

extension BoardToolLabel on BoardTool {
  String get label => switch (this) {
        BoardTool.select => 'Выбор',
        BoardTool.pan => 'Рука',
        BoardTool.sticky => 'Стикер',
        BoardTool.shape => 'Фигура',
        BoardTool.text => 'Текст',
        BoardTool.connector => 'Связь',
        BoardTool.frame => 'Фрейм',
        BoardTool.comment => 'Комментарий',
        BoardTool.image => 'Изображение',
      };

  IconData get icon => switch (this) {
        BoardTool.select => Icons.near_me_rounded,
        BoardTool.pan => Icons.pan_tool_alt_rounded,
        BoardTool.sticky => Icons.sticky_note_2_rounded,
        BoardTool.shape => Icons.category_outlined,
        BoardTool.text => Icons.text_fields_rounded,
        BoardTool.connector => Icons.call_split_rounded,
        BoardTool.frame => Icons.crop_free_rounded,
        BoardTool.comment => Icons.comment_outlined,
        BoardTool.image => Icons.image_outlined,
      };
}

extension ShapeKindLabel on ShapeKind {
  String get label => switch (this) {
        ShapeKind.rectangle => 'Прямоугольник',
        ShapeKind.ellipse => 'Эллипс',
        ShapeKind.triangle => 'Треугольник',
        ShapeKind.diamond => 'Ромб',
      };

  IconData get icon => switch (this) {
        ShapeKind.rectangle => Icons.rectangle_outlined,
        ShapeKind.ellipse => Icons.circle_outlined,
        ShapeKind.triangle => Icons.change_history_rounded,
        ShapeKind.diamond => Icons.diamond_outlined,
      };
}
