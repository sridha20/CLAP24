
import 'package:flutter_test/flutter_test.dart';

import 'package:clap24/main.dart';

void main() {
  group('CLAP input formatters', () {
    test('converts Hindi numerals into English numerals', () {
      final formatter = EnglishDigitsFormatter();

      final result = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(text: '१२३४५६'),
      );

      expect(result.text, '123456');
    });

    test('converts email input to lowercase', () {
      final formatter = LowerCaseTextFormatter();

      final result = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(text: 'TEST@CLAP.COM'),
      );

      expect(result.text, 'test@clap.com');
    });
  });
}
