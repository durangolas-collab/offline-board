import 'dart:convert';
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_board/models/board.dart';
import 'package:offline_board/models/board_element.dart';
import 'package:offline_board/models/enums.dart';
import 'package:offline_board/services/board_file.dart';

void main() {
  test('картинка и привязанная связь переживают экспорт/импорт .oboard', () {
    const png =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAFgwJ/lK3r9wAAAABJRU5ErkJggg==';
    final board = Board(id: 'board1', name: 'Тест');
    board.elements.addAll(<BoardElement>[
      StickyElement(
        id: 'sticky1',
        x: 10,
        y: 20,
        width: 180,
        height: 180,
        text: 'Привет',
      ),
      ImageElement(
        id: 'image1',
        base64: png,
        x: 30,
        y: 40,
        width: 280,
        height: 200,
        name: 'pic.png',
        mime: 'image/png',
      ),
      LineElement(
        id: 'line1',
        start: const Offset(50, 60),
        end: const Offset(100, 120),
        fromId: 'sticky1',
        toId: 'image1',
        fromSide: ConnectorSide.right,
        toSide: ConnectorSide.left,
      ),
    ]);

    final encoded = BoardFile.encode(board);
    expect(encoded, contains(png));

    final decoded = BoardFile.decode(encoded);
    expect(decoded.elements.length, 3);

    final image = decoded.elements.whereType<ImageElement>().single;
    expect(image.base64, png);
    expect(image.bytes, base64Decode(png));

    final line = decoded.elements.whereType<LineElement>().single;
    expect(line.fromId, 'sticky1');
    expect(line.toId, 'image1');
    expect(line.fromSide, ConnectorSide.right);
    expect(line.toSide, ConnectorSide.left);
  });

  test('файл без данных изображения отвергается при импорте', () {
    final board = Board(id: 'board2', name: 'Битый');
    board.elements.add(ImageElement(
      id: 'image1',
      base64: '',
      x: 0,
      y: 0,
      width: 10,
      height: 10,
    ));
    expect(
      () => BoardFile.validateImages(board),
      throwsA(isA<FormatException>()),
    );
  });
}
