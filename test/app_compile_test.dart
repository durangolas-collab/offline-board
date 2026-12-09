import 'package:flutter_test/flutter_test.dart';
import 'package:offline_board/app.dart';

void main() {
  test('UI-код приложения компилируется', () {
    expect(const OfflineBoardApp(), isA<OfflineBoardApp>());
  });
}
