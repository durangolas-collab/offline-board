import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_board/models/board.dart';
import 'package:offline_board/models/board_element.dart';
import 'package:offline_board/services/board_file.dart';

void main() {
  test('сериализация и десериализация доски', () {
    final board = Board(id: 'test-id', name: 'Тестовая доска');
    board.elements
      ..add(StickyElement(id: 'sticky-1', text: 'Привет', x: 10, y: 20))
      ..add(LineElement(id: 'line-1', start: Offset.zero, end: const Offset(40, 55)));
    board.comments.add(BoardComment(id: 'c1', x: 5, y: 5, text: 'Комментарий'));
    board.groups.add(BoardGroup(id: 'g1', elementIds: const <String>['sticky-1']));

    final json = BoardFile.encode(board);
    final restored = BoardFile.decode(json);

    expect(restored.id, 'test-id');
    expect(restored.name, 'Тестовая доска');
    expect(restored.elements.length, 2);
    expect(restored.comments.single.text, 'Комментарий');
    expect(restored.groups.single.elementIds, <String>['sticky-1']);

    final sticky = restored.elements.firstWhere((e) => e.id == 'sticky-1') as StickyElement;
    expect(sticky.text, 'Привет');
    expect(sticky.x, 10);

    final line = restored.elements.firstWhere((e) => e.id == 'line-1') as LineElement;
    expect(line.start, Offset.zero);
    expect(line.end, const Offset(40, 55));
  });

  test('текст объекта копируется целиком', () {
    expect(
      elementText(StickyElement(id: 's', text: 'Первая строка\nВторая строка')),
      'Первая строка\nВторая строка',
    );
    expect(elementText(TextElement(id: 't', text: 'Заголовок')), 'Заголовок');
    expect(elementText(ShapeElement(id: 'sh', text: 'Фигура')), 'Фигура');
    expect(
      elementText(LineElement(id: 'l', start: Offset.zero, end: const Offset(1, 1))),
      '',
    );
  });
}
