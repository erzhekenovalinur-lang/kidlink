import 'package:flutter_test/flutter_test.dart';
import 'package:kidlink/core/pairing_code.dart';

void main() {
  test('код привязки: 8 символов из безопасного алфавита', () {
    for (var i = 0; i < 50; i++) {
      final c = generatePairingCode();
      expect(RegExp(r'^[A-HJ-NP-Z2-9]{8}$').hasMatch(c), isTrue);
    }
  });
}
