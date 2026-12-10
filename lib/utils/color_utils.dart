import 'package:flutter/material.dart';

/// Храним цвета как 32-битное ARGB целое, чтобы формат файла был
/// стабильным между версиями Flutter и не зависел от сериализации Color.
int colorToInt(Color c) => c.toARGB32();

Color intToColor(int value) => Color(value);

String colorToHex(Color c) {
  final v = colorToInt(c);
  return '#${v.toRadixString(16).padLeft(8, '0').toUpperCase()}';
}

Color? hexToColor(String? s) {
  if (s == null) return null;
  var v = s.trim();
  if (v.isEmpty) return null;
  if (v.startsWith('#')) v = v.substring(1);
  if (v.length == 6) v = 'FF$v';
  if (v.length != 8) return null;
  final int? parsed = int.tryParse(v, radix: 16);
  return parsed == null ? null : intToColor(parsed);
}

/// Палитра стикеров/фигур в стиле Miro.
const List<Color> kPalette = <Color>[
  Color(0xFFFFE566), // yellow
  Color(0xFFFFB3A7), // coral
  Color(0xFFFFD6E0), // pink
  Color(0xFFD5C7FF), // purple
  Color(0xFFB8E6FF), // blue
  Color(0xFFBFF3D6), // green
  Color(0xFFFFFFFF), // white
  Color(0xFF2B2E3A), // dark
];

/// Контрастная палитра для линий, стрелок и обводок.
const List<Color> kLinePalette = <Color>[
  Color(0xFF2B2E3A), // графит
  Color(0xFFE53935), // красный
  Color(0xFF1E88E5), // синий
  Color(0xFF43A047), // зелёный
  Color(0xFFFB8C00), // оранжевый
  Color(0xFF8E24AA), // фиолетовый
  Color(0xFF6D4C41), // коричневый
  Color(0xFF9E9E9E), // серый
];
