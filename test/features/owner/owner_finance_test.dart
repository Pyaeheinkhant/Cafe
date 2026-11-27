import 'package:flutter_test/flutter_test.dart';
import 'package:cafe_ordering_app/features/owner/domain/owner_finance.dart';

void main() {
  test('margin uses revenue and exposes loss-making prices', () {
    expect(marginPercent(10, 4), 60);
    expect(marginPercent(5, 6), -20);
    expect(marginPercent(0, 4), 0);
  });
  test('suggestion rounds up to protect the requested margin', () {
    final price = suggestedPrice(4.2, 65);
    expect(price, 12);
    expect(marginPercent(price, 4.2), greaterThanOrEqualTo(65));
    expect(suggestedPrice(1, 33), 1.50);
  });
  test('invalid pricing inputs are rejected', () {
    for (final margin in [-1.0, 100.0, double.nan]) {
      expect(() => suggestedPrice(4, margin), throwsArgumentError);
    }
    expect(() => suggestedPrice(0, 65), throwsArgumentError);
    expect(() => suggestedPrice(double.infinity, 65), throwsArgumentError);
  });
  test('dashboard days distinguish month and year boundaries', () {
    expect(sameDay(DateTime(2026, 11, 2, 1), DateTime(2026, 11, 2, 23)), isTrue);
    expect(sameDay(DateTime(2026, 11, 2), DateTime(2026, 12, 2)), isFalse);
    expect(sameDay(DateTime(2026, 11, 2), DateTime(2025, 11, 2)), isFalse);
  });
}
