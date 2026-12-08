/// Exact integer-paise monetary value to eliminate IEEE-754 floating-point drift.
///
/// 1 INR (₹1.00) = 100 paise.
class Money implements Comparable<Money> {
  const Money(this.paise);

  static const Money zero = Money(0);

  /// Monetary amount stored as integer paise (1/100th of a Rupee).
  final int paise;

  factory Money.fromPaise(int paise) => Money(paise);

  /// Converts a rupee literal (e.g. `1285.50`) to exact paise by rounding.
  factory Money.fromRupees(double rupees) => Money((rupees * 100).round());

  /// Parses a decimal string (e.g. `"1285.5"`, `"-42.05"`) without using `double`.
  static Money? tryParse(String input) {
    final trimmed = input.trim().replaceAll(',', '').replaceAll('₹', '');
    if (trimmed.isEmpty) return null;

    var negative = false;
    var body = trimmed;
    if (body.startsWith('-')) {
      negative = true;
      body = body.substring(1);
    } else if (body.startsWith('+')) {
      body = body.substring(1);
    }
    if (body.isEmpty) return null;

    final parts = body.split('.');
    if (parts.length > 2) return null;

    final wholePart = parts[0].isEmpty ? '0' : parts[0];
    if (!RegExp(r'^\d+$').hasMatch(wholePart)) return null;

    var fracPart = parts.length == 2 ? parts[1] : '';
    if (fracPart.isNotEmpty && !RegExp(r'^\d+$').hasMatch(fracPart)) {
      return null;
    }

    // Pad or round fractional digits to 2 decimal places (paise).
    final whole = int.tryParse(wholePart);
    if (whole == null) return null;

    var paiseFrac = 0;
    if (fracPart.length == 1) {
      paiseFrac = int.parse(fracPart) * 10;
    } else if (fracPart.length == 2) {
      paiseFrac = int.parse(fracPart);
    } else if (fracPart.length > 2) {
      paiseFrac = int.parse(fracPart.substring(0, 2));
      final roundDigit = int.parse(fracPart[2]);
      if (roundDigit >= 5) {
        paiseFrac += 1;
      }
    }

    final total = whole * 100 + paiseFrac;
    return Money(negative ? -total : total);
  }

  bool get isZero => paise == 0;
  bool get isPositive => paise > 0;
  bool get isNegative => paise < 0;

  Money abs() => Money(paise.abs());

  Money operator +(Money other) => Money(paise + other.paise);
  Money operator -(Money other) => Money(paise - other.paise);
  Money operator -() => Money(-paise);
  Money operator *(int quantity) => Money(paise * quantity);

  bool operator <(Money other) => paise < other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator >=(Money other) => paise >= other.paise;

  /// Exact half-up division by a positive integer [divisor].
  Money dividedHalfUp(int divisor) {
    assert(divisor > 0);
    if (paise == 0) return Money.zero;
    final sign = paise < 0 ? -1 : 1;
    final absVal = paise.abs();
    final rounded = (absVal * 2 + divisor) ~/ (2 * divisor);
    return Money(sign * rounded);
  }

  /// Computes `(this * numerator) / denominator` with half-up rounding to paise.
  Money proportionalShare(int numerator, int denominator) {
    assert(denominator > 0);
    if (paise == 0 || numerator == 0) return Money.zero;
    final product = paise * numerator;
    final sign = product < 0 ? -1 : 1;
    final absProd = product.abs();
    final rounded = (absProd * 2 + denominator) ~/ (2 * denominator);
    return Money(sign * rounded);
  }

  /// Computes percentage `(numerator / denominator) * 100`.
  static double percentOf(Money numerator, Money denominator) {
    if (denominator.paise == 0) return 0.0;
    return (numerator.paise * 100.0) / denominator.paise;
  }

  /// Formats using Indian numbering system (`₹1,23,456.78`) using pure string math.
  String format({bool showSign = false, bool showSymbol = true}) {
    final isNeg = paise < 0;
    final absPaise = paise.abs();
    final rupees = absPaise ~/ 100;
    final remPaise = (absPaise % 100).toString().padLeft(2, '0');
    final groupedRupees = _formatIndianInt(rupees);

    final prefix = isNeg
        ? '-'
        : (showSign && paise > 0)
            ? '+'
            : '';
    final symbol = showSymbol ? '₹' : '';
    return '$prefix$symbol$groupedRupees.$remPaise';
  }

  /// Compact formatting for tight badges (e.g. `₹1.25L` or `₹42.5K`).
  String formatCompact({bool showSign = false}) {
    final isNeg = paise < 0;
    final absRupees = paise.abs() / 100.0;
    final prefix = isNeg
        ? '-'
        : (showSign && paise > 0)
            ? '+'
            : '';
    if (absRupees >= 10000000) {
      return '$prefix₹${(absRupees / 10000000).toStringAsFixed(2)}Cr';
    }
    if (absRupees >= 100000) {
      return '$prefix₹${(absRupees / 100000).toStringAsFixed(2)}L';
    }
    return format(showSign: showSign);
  }

  static String formatPercent(double percent, {bool showSign = true}) {
    final prefix = (showSign && percent > 0) ? '+' : '';
    return '$prefix${percent.toStringAsFixed(2)}%';
  }

  static String _formatIndianInt(int value) {
    final digits = value.toString();
    if (digits.length <= 3) return digits;

    final lastThree = digits.substring(digits.length - 3);
    var remaining = digits.substring(0, digits.length - 3);
    final groups = <String>[];

    while (remaining.length > 2) {
      groups.add(remaining.substring(remaining.length - 2));
      remaining = remaining.substring(0, remaining.length - 2);
    }
    if (remaining.isNotEmpty) {
      groups.add(remaining);
    }

    return '${groups.reversed.join(',')},$lastThree';
  }

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  @override
  String toString() => format();
}
