double marginPercent(double price, double cost) =>
    price > 0 ? (price - cost) / price * 100 : 0;

double suggestedPrice(double cost, double targetMargin) {
  if (!cost.isFinite || cost <= 0 || !targetMargin.isFinite ||
      targetMargin < 0 || targetMargin >= 100) {
    throw ArgumentError('Cost must be positive and margin from 0 to below 100.');
  }
  // Remove sub-cent floating-point noise before rounding to the next cent.
  final cents = cost / (1 - targetMargin / 100) * 100;
  return (cents - 1e-9).ceil() / 100;
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
