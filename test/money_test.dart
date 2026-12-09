import 'package:flutter_test/flutter_test.dart';
import 'package:zero21_trading/core/money/money.dart';

void main() {
  group('Money exact decimal arithmetic', () {
    test('0.1 + 0.2 equals exact 0.3 without float drift', () {
      final a = Money.tryParse('0.1')!;
      final b = Money.tryParse('0.2')!;
      final c = Money.tryParse('0.3')!;
      expect(a + b, equals(c));
      expect((a + b).format(), equals('₹0.30'));
    });

    test('formats Indian numbering system accurately', () {
      expect(const Money(50000000).format(), equals('₹5,00,000.00'));
      expect(const Money(12345678).format(), equals('₹1,23,456.78'));
      expect(const Money(-45020).format(), equals('-₹450.20'));
      expect(
        const Money(45020).format(showSign: true),
        equals('+₹450.20'),
      );
      expect(
        const Money(128550).format(showSign: true, showSymbol: false),
        equals('+1,285.50'),
      );
    });

    test('tryParse handles commas, signs, and rounding', () {
      expect(Money.tryParse('₹1,285.5'), equals(const Money(128550)));
      expect(Money.tryParse('-42.05'), equals(const Money(-4205)));
      expect(Money.tryParse('100.005'), equals(const Money(10001)));
      expect(Money.tryParse('abc'), isNull);
    });

    test('half-up division and proportional share stay exact in paise', () {
      const invested = Money(30005); // ₹300.05 across 3 shares
      expect(invested.dividedHalfUp(3), equals(const Money(10002))); // ₹100.02
      expect(invested.proportionalShare(1, 3), equals(const Money(10002)));
    });
  });
}
