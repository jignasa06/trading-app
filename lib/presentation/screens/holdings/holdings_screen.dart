import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/stocks_catalog.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/market_feed.dart';
import '../../../data/stores/portfolio_store.dart';
import '../../../domain/models/holding.dart';
import '../../../domain/models/stock_quote.dart';
import '../../widgets/empty_state_view.dart';
import '../trade/trade_ticket_screen.dart';

/// Feature 4: Portfolio Holdings view with real-time aggregate summary,
/// dynamic P&L sorting, and isolated per-row tick updates.
class HoldingsScreen extends StatefulWidget {
  const HoldingsScreen({
    super.key,
    required this.portfolioStore,
    required this.marketFeed,
    required this.onExploreMarket,
  });

  final PortfolioStore portfolioStore;
  final MarketFeed marketFeed;
  final VoidCallback onExploreMarket;

  @override
  State<HoldingsScreen> createState() => _HoldingsScreenState();
}

class _HoldingsScreenState extends State<HoldingsScreen> {
  HoldingsSortField _sortField = HoldingsSortField.pnl;
  bool _ascending = false; // Default: P&L descending
  late List<String> _sortedSymbols;

  @override
  void initState() {
    super.initState();
    _sortedSymbols = _computeSortedSymbols();
    widget.portfolioStore.addListener(_onStoreOrTickChanged);
    widget.marketFeed.batchTickListenable.addListener(_onStoreOrTickChanged);
  }

  @override
  void didUpdateWidget(covariant HoldingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.portfolioStore != widget.portfolioStore) {
      oldWidget.portfolioStore.removeListener(_onStoreOrTickChanged);
      widget.portfolioStore.addListener(_onStoreOrTickChanged);
    }
    if (oldWidget.marketFeed != widget.marketFeed) {
      oldWidget.marketFeed.batchTickListenable
          .removeListener(_onStoreOrTickChanged);
      widget.marketFeed.batchTickListenable.addListener(_onStoreOrTickChanged);
    }
  }

  @override
  void dispose() {
    widget.portfolioStore.removeListener(_onStoreOrTickChanged);
    widget.marketFeed.batchTickListenable.removeListener(_onStoreOrTickChanged);
    super.dispose();
  }

  List<String> _computeSortedSymbols() {
    return widget.portfolioStore
        .sortedHoldings(field: _sortField, ascending: _ascending)
        .map((h) => h.symbol)
        .toList();
  }

  void _onStoreOrTickChanged() {
    if (!mounted) return;
    final nextOrder = _computeSortedSymbols();
    // Only rebuild the ListView when holdings membership or sort order changes.
    if (!listEquals(nextOrder, _sortedSymbols)) {
      setState(() {
        _sortedSymbols = nextOrder;
      });
    }
  }

  void _onChangeSort(HoldingsSortField field) {
    setState(() {
      if (_sortField == field) {
        _ascending = !_ascending;
      } else {
        _sortField = field;
        _ascending = field == HoldingsSortField.symbol;
      }
      _sortedSymbols = _computeSortedSymbols();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.portfolioStore,
      builder: (context, _) {
        if (widget.portfolioStore.holdings.isEmpty) {
          return EmptyStateView(
            icon: Icons.pie_chart_outline_rounded,
            title: 'No Holdings Yet',
            subtitle:
                'Place a Buy order from Watchlist or Market Overview to start building your portfolio.',
            actionLabel: 'Browse Market',
            onAction: widget.onExploreMarket,
          );
        }

        return Column(
          children: [
            _AggregateSummaryCard(
              portfolioStore: widget.portfolioStore,
              marketFeed: widget.marketFeed,
            ),
            _SortBar(
              activeField: _sortField,
              ascending: _ascending,
              count: _sortedSymbols.length,
              onSelectField: _onChangeSort,
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                itemCount: _sortedSymbols.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final symbol = _sortedSymbols[index];
                  final holding = widget.portfolioStore.holdingFor(symbol);
                  if (holding == null) return const SizedBox.shrink();

                  return _HoldingRow(
                    key: ValueKey('holding_$symbol'),
                    holding: holding,
                    quoteListenable: widget.marketFeed.quoteListenable(symbol),
                    onTap: () => TradeTicketScreen.open(
                      context,
                      symbol: symbol,
                      marketFeed: widget.marketFeed,
                      portfolioStore: widget.portfolioStore,
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AggregateSummaryCard extends StatelessWidget {
  const _AggregateSummaryCard({
    required this.portfolioStore,
    required this.marketFeed,
  });

  final PortfolioStore portfolioStore;
  final MarketFeed marketFeed;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([
          portfolioStore,
          marketFeed.batchTickListenable,
        ]),
        builder: (context, _) {
          final summary = portfolioStore.computeSummary();
          final isProfit = summary.totalPnl.paise >= 0;
          final pnlColor = summary.totalPnl.isZero
              ? AppColors.textSecondary
              : (isProfit ? AppColors.positive : AppColors.negative);

          return Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _MetricBlock(
                        label: 'Invested',
                        value: summary.totalInvested.format(),
                      ),
                    ),
                    Expanded(
                      child: _MetricBlock(
                        label: 'Current Value',
                        value: summary.totalCurrentValue.format(),
                        crossAxisAlignment: CrossAxisAlignment.end,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total P&L',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          summary.totalPnl.format(showSign: true),
                          style: AppTheme.tabularNumber.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: pnlColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: pnlColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            Money.formatPercent(summary.totalPnlPercent),
                            style: AppTheme.tabularNumber.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: pnlColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MetricBlock extends StatelessWidget {
  const _MetricBlock({
    required this.label,
    required this.value,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final String label;
  final String value;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTheme.tabularNumber.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _SortBar extends StatelessWidget {
  const _SortBar({
    required this.activeField,
    required this.ascending,
    required this.count,
    required this.onSelectField,
  });

  final HoldingsSortField activeField;
  final bool ascending;
  final int count;
  final ValueChanged<HoldingsSortField> onSelectField;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          Text(
            'HOLDINGS ($count)',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: AppColors.textMuted,
            ),
          ),
          const Spacer(),
          _SortPill(
            label: 'P&L',
            active: activeField == HoldingsSortField.pnl,
            ascending: ascending,
            onTap: () => onSelectField(HoldingsSortField.pnl),
          ),
          const SizedBox(width: 6),
          _SortPill(
            label: 'Value',
            active: activeField == HoldingsSortField.currentValue,
            ascending: ascending,
            onTap: () => onSelectField(HoldingsSortField.currentValue),
          ),
          const SizedBox(width: 6),
          _SortPill(
            label: 'Symbol',
            active: activeField == HoldingsSortField.symbol,
            ascending: ascending,
            onTap: () => onSelectField(HoldingsSortField.symbol),
          ),
        ],
      ),
    );
  }
}

class _SortPill extends StatelessWidget {
  const _SortPill({
    required this.label,
    required this.active,
    required this.ascending,
    required this.onTap,
  });

  final String label;
  final bool active;
  final bool ascending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? AppColors.accent.withValues(alpha: 0.16)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? AppColors.accent : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
            if (active) ...[
              const SizedBox(width: 3),
              Icon(
                ascending ? Icons.arrow_upward : Icons.arrow_downward,
                size: 12,
                color: AppColors.accent,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HoldingRow extends StatelessWidget {
  const _HoldingRow({
    super.key,
    required this.holding,
    required this.quoteListenable,
    required this.onTap,
  });

  final Holding holding;
  final ValueListenable<StockQuote> quoteListenable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stock = StocksCatalog.find(holding.symbol);
    final avgCostText = holding.avgCost.format();

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        holding.symbol,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${holding.quantity} qty',
                          style: AppTheme.tabularNumber.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Avg $avgCostText${stock != null ? ' • ${stock.sector}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.tabularNumber.copyWith(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            RepaintBoundary(
              child: ValueListenableBuilder<StockQuote>(
                valueListenable: quoteListenable,
                builder: (context, quote, _) {
                  final currentValue = holding.currentValueAt(quote.ltp);
                  final pnl = holding.pnlAt(quote.ltp);
                  final pnlPct = holding.pnlPercentAt(quote.ltp);
                  final isGain = pnl.paise >= 0;
                  final pnlColor = pnl.isZero
                      ? AppColors.textSecondary
                      : (isGain ? AppColors.positive : AppColors.negative);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${pnl.format(showSign: true)} (${Money.formatPercent(pnlPct)})',
                        style: AppTheme.tabularNumber.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: pnlColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Val ${currentValue.format()} • LTP ${quote.ltp.format()}',
                        style: AppTheme.tabularNumber.copyWith(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
