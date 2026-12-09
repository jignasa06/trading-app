import '../../core/money/money.dart';

/// Immutable portfolio holding with exact integer-paise invested basis.
class Holding {
  const Holding({
    required this.symbol,
    required this.quantity,
    required this.invested,
  }) : assert(quantity > 0);

  final String symbol;
  final int quantity;
  final Money invested;

  /// Weighted-average cost per share rounded half-up to the nearest paisa.
  Money get avgCost => invested.dividedHalfUp(quantity);

  Money currentValueAt(Money ltp) => ltp * quantity;

  Money pnlAt(Money ltp) => currentValueAt(ltp) - invested;

  double pnlPercentAt(Money ltp) => Money.percentOf(pnlAt(ltp), invested);

  Holding copyWith({
    int? quantity,
    Money? invested,
  }) {
    return Holding(
      symbol: symbol,
      quantity: quantity ?? this.quantity,
      invested: invested ?? this.invested,
    );
  }

  Map<String, dynamic> toJson() => {
        'symbol': symbol,
        'quantity': quantity,
        'investedPaise': invested.paise,
      };

  factory Holding.fromJson(Map<String, dynamic> json) {
    return Holding(
      symbol: json['symbol'] as String,
      quantity: (json['quantity'] as num).toInt(),
      invested: Money.fromPaise((json['investedPaise'] as num).toInt()),
    );
  }
}
