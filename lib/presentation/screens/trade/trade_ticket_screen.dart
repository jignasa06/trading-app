import 'package:flutter/material.dart';

import '../../../core/constants/stocks_catalog.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/market_feed.dart';
import '../../../data/stores/portfolio_store.dart';
import '../../../domain/models/order.dart';
import '../../../domain/models/stock_quote.dart';
import '../../widgets/price_flash_cell.dart';
import 'order_confirmation_screen.dart';

/// Feature 3: Simulated market Buy/Sell order ticket with live LTP,
/// real-time order value, inline validation, and atomic submission.
class TradeTicketScreen extends StatefulWidget {
  const TradeTicketScreen({
    super.key,
    required this.initialSymbol,
    required this.marketFeed,
    required this.portfolioStore,
    this.initialSide = OrderSide.buy,
  });

  final String initialSymbol;
  final MarketFeed marketFeed;
  final PortfolioStore portfolioStore;
  final OrderSide initialSide;

  static Future<void> open(
    BuildContext context, {
    required String symbol,
    required MarketFeed marketFeed,
    required PortfolioStore portfolioStore,
    OrderSide initialSide = OrderSide.buy,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TradeTicketScreen(
          initialSymbol: symbol,
          marketFeed: marketFeed,
          portfolioStore: portfolioStore,
          initialSide: initialSide,
        ),
      ),
    );
  }

  @override
  State<TradeTicketScreen> createState() => _TradeTicketScreenState();
}

class _TradeTicketScreenState extends State<TradeTicketScreen> {
  late String _symbol;
  late OrderSide _side;
  late final TextEditingController _qtyController;
  bool _hasInteracted = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _symbol = widget.initialSymbol;
    _side = widget.initialSide;
    _qtyController = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  void _setQuantityText(String value) {
    setState(() {
      _hasInteracted = true;
      _qtyController.text = value;
      _qtyController.selection = TextSelection.fromPosition(
        TextPosition(offset: value.length),
      );
    });
  }

  Future<void> _submitOrder() async {
    if (_submitting) return;
    setState(() {
      _hasInteracted = true;
    });

    final liveQuote = widget.marketFeed.quote(_symbol);
    final check = widget.portfolioStore.validateOrder(
      symbol: _symbol,
      side: _side,
      rawQuantity: _qtyController.text,
      ltp: liveQuote.ltp,
    );

    if (!check.isValid) {
      setState(() {});
      return;
    }

    setState(() => _submitting = true);
    final result = await widget.portfolioStore.placeOrder(
      symbol: _symbol,
      side: _side,
      rawQuantity: _qtyController.text,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (!result.success || result.order == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.errorMessage ?? 'Order could not be executed.'),
          backgroundColor: AppColors.negative,
        ),
      );
      return;
    }

    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OrderConfirmationScreen(
          order: result.order!,
          updatedBalance: widget.portfolioStore.walletBalance,
          updatedHolding: widget.portfolioStore.holdingFor(_symbol),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stock = StocksCatalog.find(_symbol);
    final quoteListenable = widget.marketFeed.quoteListenable(_symbol);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Ticket'),
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.portfolioStore,
          builder: (context, _) {
            final walletBalance = widget.portfolioStore.walletBalance;
            final heldQty = widget.portfolioStore.heldQuantity(_symbol);
            final holding = widget.portfolioStore.holdingFor(_symbol);

            return ValueListenableBuilder<StockQuote>(
              valueListenable: quoteListenable,
              builder: (context, quote, _) {
                final validation = widget.portfolioStore.validateOrder(
                  symbol: _symbol,
                  side: _side,
                  rawQuantity: _qtyController.text,
                  ltp: quote.ltp,
                );

                final projectedValue = validation.estimatedValue ?? Money.zero;
                final showInlineError = _hasInteracted && !validation.isValid;
                final isBuy = _side == OrderSide.buy;
                final sideColor = isBuy ? AppColors.positive : AppColors.negative;

                final maxAffordable = quote.ltp.paise > 0
                    ? walletBalance.paise ~/ quote.ltp.paise
                    : 0;
                final maxQty = isBuy ? maxAffordable : heldQty;

                return Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Stock Header & Live Quote Card
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          DropdownButtonHideUnderline(
                                            child: DropdownButton<String>(
                                              value: _symbol,
                                              isDense: true,
                                              dropdownColor:
                                                  AppColors.surfaceElevated,
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.textPrimary,
                                              ),
                                              items: [
                                                for (final s
                                                    in StocksCatalog.all)
                                                  DropdownMenuItem(
                                                    value: s.symbol,
                                                    child: Text(s.symbol),
                                                  ),
                                              ],
                                              onChanged: (next) {
                                                if (next == null) return;
                                                setState(() {
                                                  _symbol = next;
                                                });
                                              },
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            stock?.companyName ?? _symbol,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    PriceFlashCell(
                                      quoteListenable: quoteListenable,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Side Selector (Buy / Sell)
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _SideTabButton(
                                      label: 'BUY',
                                      selected: isBuy,
                                      activeColor: AppColors.positive,
                                      onTap: () => setState(() {
                                        _side = OrderSide.buy;
                                        _hasInteracted = true;
                                      }),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: _SideTabButton(
                                      label: 'SELL',
                                      selected: !isBuy,
                                      activeColor: AppColors.negative,
                                      onTap: () => setState(() {
                                        _side = OrderSide.sell;
                                        _hasInteracted = true;
                                      }),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Quantity Input + Quick Presets
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'Quantity (Market Order)',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        Text(
                                          'Held: $heldQty shares',
                                          style:
                                              AppTheme.tabularNumber.copyWith(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: heldQty > 0
                                                ? AppColors.textPrimary
                                                : AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    TextField(
                                      key: const Key('trade_qty_field'),
                                      controller: _qtyController,
                                      keyboardType: const TextInputType
                                          .numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                      style: AppTheme.tabularNumber.copyWith(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Enter shares',
                                        suffixText: 'SHARES',
                                        suffixStyle: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textMuted,
                                        ),
                                        errorText: showInlineError
                                            ? validation.errorMessage
                                            : null,
                                        errorMaxLines: 2,
                                      ),
                                      onChanged: (_) {
                                        setState(() {
                                          _hasInteracted = true;
                                        });
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        for (final preset in const [
                                          1,
                                          5,
                                          10,
                                          25
                                        ])
                                          _QtyPresetChip(
                                            label: '$preset',
                                            onTap: () => _setQuantityText(
                                                preset.toString()),
                                          ),
                                        _QtyPresetChip(
                                          label: 'MAX ($maxQty)',
                                          onTap: maxQty > 0
                                              ? () => _setQuantityText(
                                                  maxQty.toString())
                                              : null,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Live Order Summary & Wallet Card
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  children: [
                                    _SummaryRow(
                                      label: 'Live Execution Price',
                                      value: quote.ltp.format(),
                                    ),
                                    const SizedBox(height: 10),
                                    _SummaryRow(
                                      label: 'Estimated Order Value',
                                      value: validation.estimatedValue != null
                                          ? projectedValue.format()
                                          : '₹0.00',
                                      highlight: true,
                                    ),
                                    const Divider(height: 22),
                                    _SummaryRow(
                                      label: 'Available Wallet Balance',
                                      value: walletBalance.format(),
                                      valueColor: (isBuy &&
                                              validation.estimatedValue !=
                                                  null &&
                                              projectedValue > walletBalance)
                                          ? AppColors.negative
                                          : AppColors.textPrimary,
                                    ),
                                    if (holding != null) ...[
                                      const SizedBox(height: 10),
                                      _SummaryRow(
                                        label: 'Current Avg Cost',
                                        value: holding.avgCost.format(),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Pinned Submit Action Bar
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        border: Border(top: BorderSide(color: AppColors.border)),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          key: const Key('trade_submit_button'),
                          style: FilledButton.styleFrom(
                            backgroundColor: validation.isValid
                                ? sideColor
                                : AppColors.surfaceElevated,
                            foregroundColor: validation.isValid
                                ? Colors.white
                                : AppColors.textMuted,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _submitting ? null : _submitOrder,
                          child: _submitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  '${isBuy ? 'Place Buy' : 'Place Sell'} Order'
                                  '${validation.isValid ? ' • ${projectedValue.format()}' : ''}',
                                  style: AppTheme.tabularNumber.copyWith(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _SideTabButton extends StatelessWidget {
  const _SideTabButton({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _QtyPresetChip extends StatelessWidget {
  const _QtyPresetChip({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          label,
          style: AppTheme.tabularNumber.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: onTap != null ? AppColors.textPrimary : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.highlight = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool highlight;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: AppTheme.tabularNumber.copyWith(
            fontSize: highlight ? 16 : 13.5,
            fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
            color: valueColor ?? AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
