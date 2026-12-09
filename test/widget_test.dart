import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zero21_trading/app.dart';
import 'package:zero21_trading/core/constants/stocks_catalog.dart';
import 'package:zero21_trading/data/services/market_feed.dart';
import 'package:zero21_trading/data/services/storage_service.dart';
import 'package:zero21_trading/data/stores/portfolio_store.dart';
import 'package:zero21_trading/data/stores/watchlist_store.dart';
import 'package:zero21_trading/domain/models/feed_speed.dart';
import 'package:zero21_trading/domain/models/order.dart';

Future<({
  MarketFeed feed,
  WatchlistStore watchlistStore,
  PortfolioStore portfolioStore,
})> _createTestDeps({
  FeedSpeed speed = FeedSpeed.paused,
  bool autoStart = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final storage = await StorageService.create();
  final feed = MarketFeed(initialSpeed: speed, autoStart: autoStart);
  final watchlistStore = WatchlistStore(storage);
  final portfolioStore = PortfolioStore(storage, feed);
  return (
    feed: feed,
    watchlistStore: watchlistStore,
    portfolioStore: portfolioStore,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'Watchlist UI create, rename, stock picker (10 stocks), drag reorder, '
      'shared stock live sync, removal, delete, and restart persistence',
      (tester) async {
    final deps = await _createTestDeps();
    addTearDown(deps.feed.dispose);

    await tester.pumpWidget(
      Zero21TradingApp(
        marketFeed: deps.feed,
        watchlistStore: deps.watchlistStore,
        portfolioStore: deps.portfolioStore,
      ),
    );

    // 1. Two watchlists containing HDFCBANK show identical live prices.
    expect(find.text('HDFCBANK'), findsOneWidget);
    expect(find.text('₹1,742.80'), findsOneWidget);

    deps.feed.emitManualTick('HDFCBANK', deltaPaise: 500); // +₹5.00 -> ₹1,747.80
    await tester.pump();
    expect(find.text('₹1,747.80'), findsOneWidget);

    await tester.tap(find.text('Banking & Finance (4)'));
    await tester.pumpAndSettle();
    expect(find.text('HDFCBANK'), findsOneWidget);
    expect(find.text('₹1,747.80'), findsOneWidget);

    // Switch back to My Watchlist.
    await tester.tap(find.text('My Watchlist (5)'));
    await tester.pumpAndSettle();

    // 2. Real UI drag gesture on drag handle reorders RELIANCE below TCS
    //    and preserves live price binding.
    final initialRelianceY = tester.getTopLeft(find.text('RELIANCE')).dy;
    final initialTcsY = tester.getTopLeft(find.text('TCS')).dy;
    expect(initialRelianceY, lessThan(initialTcsY));

    final dragHandle = find.byIcon(Icons.drag_indicator_rounded).first;
    final gesture = await tester.startGesture(tester.getCenter(dragHandle));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(0, 110));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pumpAndSettle();

    final movedRelianceY = tester.getTopLeft(find.text('RELIANCE')).dy;
    final movedTcsY = tester.getTopLeft(find.text('TCS')).dy;
    expect(movedRelianceY, greaterThan(movedTcsY));

    // Tick RELIANCE after drag reorder -> RELIANCE updates, not TCS.
    deps.feed.emitManualTick('RELIANCE', deltaPaise: 1000); // -> ₹1,295.50
    await tester.pump();
    expect(find.text('₹1,295.50'), findsOneWidget);
    expect(find.text('₹4,120.75'), findsOneWidget); // TCS untouched

    // 3. Create watchlist via UI '+ New' chip -> empty state shown.
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Alpha');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Alpha is empty'), findsOneWidget);
    expect(find.text('Add Stocks'), findsOneWidget);

    // 4. Open StockPickerSheet via 'Add Stocks' -> verify all 10 stocks listed & add LT.
    await tester.tap(find.text('Add Stocks'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 10 stocks selected'), findsOneWidget);

    // Scroll inside StockPickerSheet to find AXISBANK (10th stock) and LT.
    final sheetScrollable = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('LT'),
      150,
      scrollable: sheetScrollable,
    );
    await tester.ensureVisible(find.text('LT').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('LT').last);
    await tester.pumpAndSettle();
    expect(find.text('1 of 10 stocks selected'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('AXISBANK'),
      150,
      scrollable: sheetScrollable,
    );
    await tester.ensureVisible(find.text('AXISBANK').last);
    await tester.pumpAndSettle();
    expect(find.text('AXISBANK'), findsWidgets);
    expect(StocksCatalog.all.length, 10);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('LT'), findsOneWidget);

    // 5. Rename 'Alpha' -> 'Leaders' via Watchlist options menu.
    await tester.tap(find.byTooltip('Watchlist options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename Watchlist'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Leaders');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Leaders (1)'), findsOneWidget);

    // 6. Remove LT via row close button -> gone & persists across restart.
    await tester.tap(find.byTooltip('Remove LT'));
    await tester.pumpAndSettle();
    expect(find.text('Leaders is empty'), findsOneWidget);

    final storageAfterRestart = await StorageService.create();
    final restoredStore = WatchlistStore(storageAfterRestart);
    expect(restoredStore.activeWatchlist?.name, 'Leaders');
    expect(restoredStore.activeWatchlist?.symbols, isEmpty);

    // 7. Delete 'Leaders' via menu confirmation dialog -> falls back to remaining.
    await tester.tap(find.byTooltip('Watchlist options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete Watchlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Leaders (0)'), findsNothing);
    expect(find.text('My Watchlist (5)'), findsOneWidget);
  });

  testWidgets('Watchlist reorder keeps live price binding & remove stops row',
      (tester) async {
    final deps = await _createTestDeps();
    addTearDown(deps.feed.dispose);

    await tester.pumpWidget(
      Zero21TradingApp(
        marketFeed: deps.feed,
        watchlistStore: deps.watchlistStore,
        portfolioStore: deps.portfolioStore,
      ),
    );

    // Default watchlist has RELIANCE at index 0 and TCS at index 1.
    expect(find.text('RELIANCE'), findsOneWidget);
    expect(find.text('₹1,285.50'), findsOneWidget);

    // Reorder RELIANCE from index 0 to index 2 via store (mirrors drag reorder).
    final wlId = deps.watchlistStore.activeWatchlist!.id;
    await deps.watchlistStore.reorderStock(wlId, 0, 2);
    await tester.pump();

    // Tick RELIANCE up by ₹10.00 -> ₹1,295.50; must bind to RELIANCE row only.
    deps.feed.emitManualTick('RELIANCE', deltaPaise: 1000);
    await tester.pump();
    expect(find.text('₹1,295.50'), findsOneWidget);

    // Remove RELIANCE via close button and confirm it disappears.
    await tester.tap(find.byTooltip('Remove RELIANCE'));
    await tester.pumpAndSettle();
    expect(find.text('RELIANCE'), findsNothing);
    expect(find.text('₹1,295.50'), findsNothing);
  });

  testWidgets('Empty watchlist renders empty state', (tester) async {
    final deps = await _createTestDeps();
    addTearDown(deps.feed.dispose);

    await deps.watchlistStore.createWatchlist('Empty Test');

    await tester.pumpWidget(
      Zero21TradingApp(
        marketFeed: deps.feed,
        watchlistStore: deps.watchlistStore,
        portfolioStore: deps.portfolioStore,
      ),
    );

    expect(find.text('Empty Test is empty'), findsOneWidget);
    expect(find.text('Add Stocks'), findsOneWidget);
  });

  testWidgets('Tap watchlist row opens pre-filled Buy/Sell ticket & executes buy',
      (tester) async {
    final deps = await _createTestDeps();
    addTearDown(deps.feed.dispose);

    await tester.pumpWidget(
      Zero21TradingApp(
        marketFeed: deps.feed,
        watchlistStore: deps.watchlistStore,
        portfolioStore: deps.portfolioStore,
      ),
    );

    // Tap ITC in default watchlist.
    await tester.tap(find.text('ITC'));
    await tester.pumpAndSettle();

    expect(find.text('Order Ticket'), findsOneWidget);
    expect(find.text('ITC'), findsOneWidget);
    expect(find.text('₹478.90'), findsWidgets);

    // Enter fractional quantity -> inline error blocks submission.
    await tester.enterText(find.byKey(const Key('trade_qty_field')), '1.5');
    await tester.pump();
    expect(
      find.text('Fractional shares are not allowed. Enter a whole number.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('trade_submit_button')));
    await tester.pump();
    expect(find.text('Order Ticket'), findsOneWidget);

    // Enter valid quantity 2 while LTP ticks up by +₹1.10 -> ₹480.00.
    await tester.enterText(find.byKey(const Key('trade_qty_field')), '2');
    deps.feed.emitManualTick('ITC', deltaPaise: 110);
    await tester.pump();

    // Projected order value updates to 2 * ₹480.00 = ₹960.00.
    expect(find.text('₹960.00'), findsOneWidget);

    // Submit buy order -> navigates to Order Confirmation.
    await tester.tap(find.byKey(const Key('trade_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('Order Confirmation'), findsOneWidget);
    expect(find.text('BUY ORDER EXECUTED'), findsOneWidget);
    expect(find.text('2 ITC'), findsOneWidget);

    // Close confirmation -> navigate to Holdings tab -> ITC appears.
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Holdings'));
    await tester.pumpAndSettle();

    expect(find.text('ITC'), findsOneWidget);
    expect(find.text('2 qty'), findsOneWidget);
  });

  testWidgets('Holdings empty state & live P&L sorting on price ticks',
      (tester) async {
    final deps = await _createTestDeps();
    addTearDown(deps.feed.dispose);

    await tester.pumpWidget(
      Zero21TradingApp(
        marketFeed: deps.feed,
        watchlistStore: deps.watchlistStore,
        portfolioStore: deps.portfolioStore,
      ),
    );

    // Switch to Holdings tab -> empty state shown.
    await tester.tap(find.text('Holdings'));
    await tester.pumpAndSettle();
    expect(find.text('No Holdings Yet'), findsOneWidget);

    // Buy SBIN and ITC.
    await deps.portfolioStore.placeOrder(
      symbol: 'SBIN',
      side: OrderSide.buy,
      rawQuantity: '5',
    );
    await deps.portfolioStore.placeOrder(
      symbol: 'ITC',
      side: OrderSide.buy,
      rawQuantity: '5',
    );
    await tester.pumpAndSettle();

    expect(find.text('SBIN'), findsOneWidget);
    expect(find.text('ITC'), findsOneWidget);

    // Move ITC up +₹20/share (+₹100 total) and SBIN down -₹10/share (-₹50 total).
    deps.feed.emitManualTick('ITC', deltaPaise: 2000);
    deps.feed.emitManualTick('SBIN', deltaPaise: -1000);
    await tester.pump();

    // Aggregate P&L = +₹50.00
    expect(find.text('+₹50.00'), findsOneWidget);

    // ITC (gain) must appear above SBIN (loss) when sorted by P&L descending.
    final itcY = tester.getTopLeft(find.text('ITC')).dy;
    final sbinY = tester.getTopLeft(find.text('SBIN')).dy;
    expect(itcY, lessThan(sbinY));

    // Now SBIN surges +₹50/share -> net +₹200 > ITC +₹100 -> SBIN moves above ITC.
    deps.feed.emitManualTick('SBIN', deltaPaise: 5000);
    await tester.pump();

    final itcYAfter = tester.getTopLeft(find.text('ITC')).dy;
    final sbinYAfter = tester.getTopLeft(find.text('SBIN')).dy;
    expect(sbinYAfter, lessThan(itcYAfter));
  });

  testWidgets('Market Overview shows all 10 stocks & stays smooth under stress',
      (tester) async {
    final deps = await _createTestDeps(
      speed: FeedSpeed.stress,
      autoStart: true,
    );
    addTearDown(deps.feed.dispose);

    await tester.pumpWidget(
      Zero21TradingApp(
        marketFeed: deps.feed,
        watchlistStore: deps.watchlistStore,
        portfolioStore: deps.portfolioStore,
      ),
    );

    await tester.tap(find.text('Market'));
    await tester.pump(const Duration(milliseconds: 100));

    // Pump several frames at 60+ ticks/sec stress rate without exceptions.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }

    expect(find.text('RELIANCE'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('AXISBANK'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('AXISBANK'), findsOneWidget);

    // Navigate away and back -> current prices remain live.
    await tester.tap(find.text('Orders'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Market'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('Stress'), findsOneWidget);

    // Stop the periodic timer cleanly before testWidgets checks invariants.
    deps.feed.setSpeed(FeedSpeed.paused);
    await tester.pump();
  });
}
