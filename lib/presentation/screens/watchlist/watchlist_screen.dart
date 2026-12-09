import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/market_feed.dart';
import '../../../data/stores/portfolio_store.dart';
import '../../../data/stores/watchlist_store.dart';
import '../../../domain/models/watchlist.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/price_flash_cell.dart';
import '../../widgets/stock_badge.dart';
import '../trade/trade_ticket_screen.dart';
import 'stock_picker_sheet.dart';

/// Feature 1: Multi-watchlist manager with drag reordering, stock removal,
/// live in-place updates, and tap-to-trade.
class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({
    super.key,
    required this.watchlistStore,
    required this.marketFeed,
    required this.portfolioStore,
  });

  final WatchlistStore watchlistStore;
  final MarketFeed marketFeed;
  final PortfolioStore portfolioStore;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: watchlistStore,
      builder: (context, _) {
        final watchlists = watchlistStore.watchlists;
        final active = watchlistStore.activeWatchlist;

        return Column(
          children: [
            _WatchlistSelectorBar(
              watchlists: watchlists,
              active: active,
              onSelect: watchlistStore.selectWatchlist,
              onCreate: () => _showCreateDialog(context),
              onRename: active == null
                  ? null
                  : () => _showRenameDialog(context, active),
              onDelete: active == null
                  ? null
                  : () => _confirmDeleteWatchlist(context, active),
              onAddStocks: active == null
                  ? null
                  : () => StockPickerSheet.show(
                        context,
                        watchlistId: active.id,
                        watchlistStore: watchlistStore,
                        marketFeed: marketFeed,
                      ),
            ),
            const Divider(height: 1),
            Expanded(
              child: active == null
                  ? EmptyStateView(
                      icon: Icons.bookmark_border_rounded,
                      title: 'No Watchlists Yet',
                      subtitle:
                          'Create a watchlist to track your favorite NSE stocks in real time.',
                      actionLabel: 'Create Watchlist',
                      onAction: () => _showCreateDialog(context),
                    )
                  : active.symbols.isEmpty
                      ? EmptyStateView(
                          icon: Icons.playlist_add_rounded,
                          title: '${active.name} is empty',
                          subtitle:
                              'Add stocks from the 10 available NSE symbols to start tracking live prices.',
                          actionLabel: 'Add Stocks',
                          onAction: () => StockPickerSheet.show(
                            context,
                            watchlistId: active.id,
                            watchlistStore: watchlistStore,
                            marketFeed: marketFeed,
                          ),
                        )
                      : _WatchlistStocksList(
                          watchlist: active,
                          watchlistStore: watchlistStore,
                          marketFeed: marketFeed,
                          portfolioStore: portfolioStore,
                        ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showCreateDialog(BuildContext context) async {
    final createdName = await showDialog<String>(
      context: context,
      builder: (context) => const _WatchlistNameDialog(
        title: 'Create Watchlist',
        confirmLabel: 'Create',
      ),
    );
    if (createdName != null && createdName.trim().isNotEmpty) {
      await watchlistStore.createWatchlist(createdName);
    }
  }

  Future<void> _showRenameDialog(
    BuildContext context,
    Watchlist watchlist,
  ) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => _WatchlistNameDialog(
        title: 'Rename Watchlist',
        confirmLabel: 'Save',
        initialName: watchlist.name,
      ),
    );
    if (newName != null && newName.trim().isNotEmpty) {
      await watchlistStore.renameWatchlist(watchlist.id, newName);
    }
  }

  Future<void> _confirmDeleteWatchlist(
    BuildContext context,
    Watchlist watchlist,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete Watchlist?'),
        content: Text(
          'Remove "${watchlist.name}" and its ${watchlist.symbols.length} stock(s)?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.negative),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await watchlistStore.deleteWatchlist(watchlist.id);
    }
  }
}

class _WatchlistSelectorBar extends StatelessWidget {
  const _WatchlistSelectorBar({
    required this.watchlists,
    required this.active,
    required this.onSelect,
    required this.onCreate,
    required this.onRename,
    required this.onDelete,
    required this.onAddStocks,
  });

  final List<Watchlist> watchlists;
  final Watchlist? active;
  final ValueChanged<String> onSelect;
  final VoidCallback onCreate;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;
  final VoidCallback? onAddStocks;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: Column(
        children: [
          SizedBox(
            height: 36,
            child: Row(
              children: [
                Expanded(
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: watchlists.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      if (index == watchlists.length) {
                        return ActionChip(
                          avatar: const Icon(Icons.add, size: 16),
                          label: const Text('New'),
                          backgroundColor: AppColors.surfaceElevated,
                          side: const BorderSide(color: AppColors.border),
                          labelStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                          onPressed: onCreate,
                        );
                      }

                      final wl = watchlists[index];
                      final isSelected = active?.id == wl.id;
                      return ChoiceChip(
                        label: Text('${wl.name} (${wl.symbols.length})'),
                        selected: isSelected,
                        showCheckmark: false,
                        selectedColor: AppColors.accent.withValues(alpha: 0.2),
                        backgroundColor: AppColors.surfaceElevated,
                        side: BorderSide(
                          color:
                              isSelected ? AppColors.accent : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                        onSelected: (_) => onSelect(wl.id),
                      );
                    },
                  ),
                ),
                if (active != null) ...[
                  IconButton(
                    tooltip: 'Add stocks',
                    icon: const Icon(Icons.playlist_add, size: 22),
                    onPressed: onAddStocks,
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Watchlist options',
                    color: AppColors.surfaceElevated,
                    onSelected: (value) {
                      if (value == 'rename') onRename?.call();
                      if (value == 'delete') onDelete?.call();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'rename',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Rename Watchlist'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.negative,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Delete Watchlist',
                              style: TextStyle(color: AppColors.negative),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WatchlistStocksList extends StatelessWidget {
  const _WatchlistStocksList({
    required this.watchlist,
    required this.watchlistStore,
    required this.marketFeed,
    required this.portfolioStore,
  });

  final Watchlist watchlist;
  final WatchlistStore watchlistStore;
  final MarketFeed marketFeed;
  final PortfolioStore portfolioStore;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: const [
              Text(
                'DRAG TO REORDER • TAP TO TRADE',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                  color: AppColors.textMuted,
                ),
              ),
              Spacer(),
              Text(
                'LTP / CHG',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            itemCount: watchlist.symbols.length,
            onReorderItem: (oldIndex, newIndex) {
              watchlistStore.reorderStock(watchlist.id, oldIndex, newIndex);
            },
            itemBuilder: (context, index) {
              final symbol = watchlist.symbols[index];
              return _WatchlistStockRow(
                // Keyed strictly by watchlist ID + symbol so live price bindings
                // follow the symbol seamlessly during drag-and-drop reordering.
                key: ValueKey('${watchlist.id}_$symbol'),
                index: index,
                symbol: symbol,
                marketFeed: marketFeed,
                onTap: () => TradeTicketScreen.open(
                  context,
                  symbol: symbol,
                  marketFeed: marketFeed,
                  portfolioStore: portfolioStore,
                ),
                onRemove: () =>
                    watchlistStore.removeStock(watchlist.id, symbol),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WatchlistStockRow extends StatelessWidget {
  const _WatchlistStockRow({
    super.key,
    required this.index,
    required this.symbol,
    required this.marketFeed,
    required this.onTap,
    required this.onRemove,
  });

  final int index;
  final String symbol;
  final MarketFeed marketFeed;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 11, 8, 11),
              child: Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        size: 20,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(child: StockIdentityTile(symbol: symbol)),
                  const SizedBox(width: 8),
                  PriceFlashCell(
                    quoteListenable: marketFeed.quoteListenable(symbol),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Remove $symbol',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    color: AppColors.textMuted,
                    onPressed: onRemove,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1, indent: 16),
        ],
      ),
    );
  }
}

class _WatchlistNameDialog extends StatefulWidget {
  const _WatchlistNameDialog({
    required this.title,
    required this.confirmLabel,
    this.initialName = '',
  });

  final String title;
  final String confirmLabel;
  final String initialName;

  @override
  State<_WatchlistNameDialog> createState() => _WatchlistNameDialogState();
}

class _WatchlistNameDialogState extends State<_WatchlistNameDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _controller.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _error = 'Watchlist name cannot be empty');
      return;
    }
    Navigator.pop(context, trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 28,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          hintText: 'e.g. Tech Leaders',
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
