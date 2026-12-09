import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/money/money.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/stock_quote.dart';

/// Isolated live price + change cell that listens to a single symbol's
/// [ValueListenable<StockQuote>] and flashes green (up) or red (down) on tick.
class PriceFlashCell extends StatefulWidget {
  const PriceFlashCell({
    super.key,
    required this.quoteListenable,
    this.crossAxisAlignment = CrossAxisAlignment.end,
  });

  final ValueListenable<StockQuote> quoteListenable;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  State<PriceFlashCell> createState() => _PriceFlashCellState();
}

class _PriceFlashCellState extends State<PriceFlashCell>
    with SingleTickerProviderStateMixin {
  late AnimationController _flashController;
  late StockQuote _quote;
  TickDirection _flashDirection = TickDirection.neutral;

  @override
  void initState() {
    super.initState();
    _quote = widget.quoteListenable.value;
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    widget.quoteListenable.addListener(_handleQuoteChanged);
  }

  @override
  void didUpdateWidget(covariant PriceFlashCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quoteListenable != widget.quoteListenable) {
      oldWidget.quoteListenable.removeListener(_handleQuoteChanged);
      _quote = widget.quoteListenable.value;
      _flashDirection = TickDirection.neutral;
      _flashController.value = 0;
      widget.quoteListenable.addListener(_handleQuoteChanged);
    }
  }

  void _handleQuoteChanged() {
    final next = widget.quoteListenable.value;
    final prev = _quote;
    if (!mounted) return;

    final hasNewTick = next.tickSeq != prev.tickSeq;
    setState(() {
      _quote = next;
      if (hasNewTick && next.lastDirection != TickDirection.neutral) {
        _flashDirection = next.lastDirection;
      }
    });

    if (hasNewTick && next.lastDirection != TickDirection.neutral) {
      _flashController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    widget.quoteListenable.removeListener(_handleQuoteChanged);
    _flashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final change = _quote.change;
    final changePct = _quote.changePercent;
    final isGain = change.paise >= 0;
    final changeColor =
        change.isZero ? AppColors.textSecondary : (isGain ? AppColors.positive : AppColors.negative);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _flashController,
        builder: (context, child) {
          final progress = _flashController.isAnimating ||
                  _flashController.value > 0 && _flashController.value < 1
              ? (1.0 - Curves.easeOut.transform(_flashController.value))
              : 0.0;

          Color? flashBg;
          Color ltpColor = AppColors.textPrimary;

          if (progress > 0.01 && _flashDirection != TickDirection.neutral) {
            final baseColor = _flashDirection == TickDirection.up
                ? AppColors.positive
                : AppColors.negative;
            flashBg = baseColor.withValues(alpha: 0.24 * progress);
            ltpColor = Color.lerp(
                  AppColors.textPrimary,
                  baseColor,
                  0.65 * progress,
                ) ??
                AppColors.textPrimary;
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: widget.crossAxisAlignment,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: flashBg ?? Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_quote.lastDirection != TickDirection.neutral)
                      Icon(
                        _quote.lastDirection == TickDirection.up
                            ? Icons.arrow_drop_up_rounded
                            : Icons.arrow_drop_down_rounded,
                        size: 18,
                        color: _quote.lastDirection == TickDirection.up
                            ? AppColors.positive
                            : AppColors.negative,
                      ),
                    Text(
                      _quote.ltp.format(),
                      style: AppTheme.tabularNumber.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ltpColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: Text(
                  '${change.format(showSign: true, showSymbol: false)} (${Money.formatPercent(changePct)})',
                  style: AppTheme.tabularNumber.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: changeColor,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
