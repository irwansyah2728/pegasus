import 'package:flutter_test/flutter_test.dart';
import 'package:pegasus/common.dart';

void main() {
  test('proof berubah kalau kata sandi beda', () {
    expect(proof('a', 'n'), proof('a', 'n'));
    expect(proof('a', 'n'), isNot(proof('b', 'n')));
  });
}
