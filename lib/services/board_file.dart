import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/board.dart';
import '../models/board_element.dart';

/// Работа с файлами доски: сериализация, импорт и экспорт.
class BoardFile {
  static const String extension = 'oboard';

  static String encode(Board board) {
    const JsonEncoder encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(board.toJson());
  }

  static Board decode(String contents) {
    if (contents.startsWith('\uFEFF')) contents = contents.substring(1);
    final dynamic raw = jsonDecode(contents);
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('Файл доски имеет неверный формат');
    }
    final board = Board.fromJson(raw);
    if (board.id.isEmpty) throw const FormatException('В файле отсутствует id доски');
    return board;
  }

  /// Проверяет, что изображения действительно лежат внутри файла .oboard.
  /// Вызывается при импорте, чтобы не принять файл с потерянными картинками.
  static void validateImages(Board board) {
    for (final element in board.elements) {
      if (element is! ImageElement) continue;
      if (element.base64.isEmpty) {
        throw const FormatException('В файле доски нет данных изображения');
      }
      try {
        base64Decode(element.base64);
      } on FormatException {
        throw const FormatException('В файле доски повреждены данные изображения');
      }
    }
  }

  static Future<Directory> get boardsDirectory async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}boards');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static String safeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    return cleaned.isEmpty ? 'board' : cleaned;
  }

  static Future<File> saveToAppStorage(Board board) async {
    final dir = await boardsDirectory;
    final file = File('${dir.path}${Platform.pathSeparator}${board.id}.$extension');
    await file.writeAsString(encode(board));
    board.touch();
    return file;
  }

  static Future<List<Board>> loadAllFromAppStorage() async {
    final dir = await boardsDirectory;
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.$extension'))
        .toList();
    final boards = <Board>[];
    for (final file in files) {
      try {
        boards.add(decode(await file.readAsString()));
      } catch (e) {
        debugPrint('Не удалось прочитать ${file.path}: $e');
      }
    }
    boards.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return boards;
  }

  static Future<void> deleteFromAppStorage(String id) async {
    final dir = await boardsDirectory;
    final file = File('${dir.path}${Platform.pathSeparator}$id.$extension');
    if (await file.exists()) await file.delete();
  }

  /// Импорт файла через системный диалог.
  static Future<Board?> pickAndImport() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>[extension, 'json'],
      allowMultiple: false,
      withData: true,
    );
    final file = result?.files.single;
    if (file == null) return null;
    String? contents;
    if (file.bytes != null) {
      contents = utf8.decode(file.bytes!);
    } else if (file.path != null) {
      contents = await File(file.path!).readAsString();
    }
    if (contents == null) return null;
    final board = decode(contents);
    validateImages(board);
    // Импортированная доска получает новый id, чтобы не перезаписать существующую.
    board.id = '${board.id}_${DateTime.now().millisecondsSinceEpoch}';
    board.touch();
    return board;
  }

  /// Экспорт: на Windows — выбор папки и запись файла, на Android — «Поделиться».
  static Future<void> export(Board board) async {
    final fileName = '${safeFileName(board.name)}.$extension';

    if (!kIsWeb && Platform.isAndroid) {
      final dir = await boardsDirectory;
      final file = File('${dir.path}${Platform.pathSeparator}${board.id}.$extension');
      await file.writeAsString(encode(board));
      await Share.shareXFiles(
        <XFile>[XFile(file.path, mimeType: 'application/json', name: fileName)],
        subject: 'Доска: ${board.name}',
      );
      return;
    }

    // Desktop (Windows/macOS/Linux).
    final directory = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Куда сохранить доску?',
    );
    if (directory == null) return;
    final target = File('${directory}${Platform.pathSeparator}$fileName');
    await target.writeAsString(encode(board));
  }
}
