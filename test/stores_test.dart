import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zero21_trading/core/constants/stocks_catalog.dart';
import 'package:zero21_trading/core/money/money.dart';
import 'package:zero21_trading/data/services/market_feed.dart';
import 'package:zero21_trading/data/services/storage_service.dart';
import 'package:zero21_trading/data/stores/portfolio_store.dart';
import 'package:zero21_trading/data/stores/watchlist_store.dart';
import 'package:zero21_trading/domain/models/feed_speed.dart';
import 'package:zero21_trading/domain/models/order.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WatchlistStore persistence and operations', () {
    test('creates, renames, reorders, removes, and restores across restarts',
        () async {
      SharedPreferences.setMockInitialValues({});
      var storage = await StorageService.create();
      var store = WatchlistStore(storage);

      expect(store.watchlists.length, 2);

      final created = await store.createWatchlist('Focus Picks');
      expect(created, isNotNull);
      expect(store.activeWatchlist?.name, 'Focus Picks');

      await store.renameWatchlist(created!.id, 'Core Tech');
      expect(store.activeWatchlist?.name, 'Core Tech');

      await store.addStock(created.id, 'TCS');
      await store.addStock(created.id, 'INFY');
      await store.addStock(created.id, 'LT');
      expect(store.activeWatchlist?.symbols, ['TCS', 'INFY', 'LT']);

      // Reorder index 0 ('TCS') to index 2 -> ['INFY', 'LT', 'TCS']
      await store.reorderStock(created.id, 0, 2);
      expect(store.activeWatchlist?.symbols, ['INFY', 'LT', 'TCS']);

      // Remove 'LT' -> ['INFY', 'TCS']
      await store.removeStock(created.id, 'LT');
      expect(store.activeWatchlist?.symbols, ['INFY', 'TCS']);

      // Simulate cold app restart with a fresh StorageService + WatchlistStore.
      storage = await StorageService.create();
      final restored = WatchlistStore(storage);
      expect(restored.watchlists.length, 3);
      expect(restored.activeWatchlist?.name, 'Core Tech');
      expect(restored.activeWatchlist?.symbols, ['INFY', 'TCS']);

      // Delete watchlist and confirm persistence.
      await restored.deleteWatchlist(created.id);
      storage = await StorageService.create();
      final afterDelete = WatchlistStore(storage);
      expect(afterDelete.watchlists.length, 2);
      expect(afterDelete.watchlists.any((w) => w.id == created.id), isFalse);
    });
  });

  group('PortfolioStore order execution, validation, and holdings', () {
    test('validates invalid quantities, insufficient balance, and overselling',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.create();
      final feed = MarketFeed(initialSpeed: FeedSpeed.paused, autoStart: false);
      addTearDown(feed.dispose);

      final portfolio = PortfolioStore(storage, feed);
      final ltp = feed.quote('RELIANCE').ltp; // ₹1,285.50

      expect(
        portfolio
            .validateOrder(
              symbol: 'RELIANCE',
              side: OrderSide.buy,
              rawQuantity: '',
              ltp: ltp,
            )
            .isValid,
        isFalse,
      );
      expect(
        portfolio
            .validateOrder(
              symbol: 'RELIANCE',
              side: OrderSide.buy,
              rawQuantity: '1.5',
              ltp: ltp,
            )
            .isValid,
        isFalse,
      );
      expect(
        portfolio
            .validateOrder(
              symbol: 'RELIANCE',
              side: OrderSide.buy,
              rawQuantity: '0',
              ltp: ltp,
            )
            .isValid,
        isFalse,
      );
      expect(
        portfolio
            .validateOrder(
              symbol: 'RELIANCE',
              side: OrderSide.buy,
              rawQuantity: '-3',
              ltp: ltp,
            )
            .isValid,
        isFalse,
      );

      // Over-balance buy (1000 shares * ₹1,285.50 = ₹12,85,500 > ₹5,00,000)
      final overBalance = portfolio.validateOrder(
        symbol: 'RELIANCE',
        side: OrderSide.buy,
        rawQuantity: '1000',
        ltp: ltp,
      );
      expect(overBalance.isValid, isFalse);
      expect(overBalance.errorMessage, contains('Insufficient balance'));

      // Sell when not held
      final noHoldingSell = portfolio.validateOrder(
        symbol: 'RELIANCE',
        side: OrderSide.sell,
        rawQuantity: '1',
        ltp: ltp,
      );
      expect(noHoldingSell.isValid, isFalse);
      expect(noHoldingSell.errorMessage, contains('do not hold'));
    });

    test('updates holdings, avg cost, wallet, orders, and restores on restart',
        () async {
      SharedPreferences.setMockInitialValues({});
      var storage = await StorageService.create();
      final feed = MarketFeed(initialSpeed: FeedSpeed.paused, autoStart: false);
      addTearDown(feed.dispose);

      final portfolio = PortfolioStore(storage, feed);
      final startBalance = portfolio.walletBalance; // ₹5,00,000.00

      // Buy 2 RELIANCE @ ₹1,285.50 = ₹2,571.00
      final res1 = await portfolio.placeOrder(
        symbol: 'RELIANCE',
        side: OrderSide.buy,
        rawQuantity: '2',
      );
      expect(res1.success, isTrue);
      expect(
        portfolio.walletBalance,
        equals(startBalance - const Money(257100)),
      );
      expect(portfolio.heldQuantity('RELIANCE'), 2);

      // Price ticks up by +₹10.00 -> ₹1,295.50
      feed.emitManualTick('RELIANCE', deltaPaise: 1000);

      // Buy 2 more RELIANCE @ ₹1,295.50 = ₹2,591.00
      final res2 = await portfolio.placeOrder(
        symbol: 'RELIANCE',
        side: OrderSide.buy,
        rawQuantity: '2',
      );
      expect(res2.success, isTrue);
      final holding = portfolio.holdingFor('RELIANCE')!;
      expect(holding.quantity, 4);
      // Total invested = 2571.00 + 2591.00 = 5162.00; avgCost = 1290.50
      expect(holding.invested, equals(const Money(516200)));
      expect(holding.avgCost, equals(const Money(129050)));

      // Oversell blocked
      final oversell = await portfolio.placeOrder(
        symbol: 'RELIANCE',
        side: OrderSide.sell,
        rawQuantity: '5',
      );
      expect(oversell.success, isFalse);

      // Partial sell 1 share
      final sellPartial = await portfolio.placeOrder(
        symbol: 'RELIANCE',
        side: OrderSide.sell,
        rawQuantity: '1',
      );
      expect(sellPartial.success, isTrue);
      expect(portfolio.heldQuantity('RELIANCE'), 3);

      // Simulate restart
      storage = await StorageService.create();
      final restored = PortfolioStore(storage, feed);
      expect(restored.walletBalance, equals(portfolio.walletBalance));
      expect(restored.heldQuantity('RELIANCE'), 3);
      expect(restored.orders.length, 3);

      // Sell remaining 3 -> holding removed
      final sellAll = await restored.placeOrder(
        symbol: 'RELIANCE',
        side: OrderSide.sell,
        rawQuantity: '3',
      );
      expect(sellAll.success, isTrue);
      expect(restored.holdingFor('RELIANCE'), isNull);
    });

    test('aggregate summary equals exact row sums and P&L sort updates dynamically',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.create();
      final feed = MarketFeed(initialSpeed: FeedSpeed.paused, autoStart: false);
      addTearDown(feed.dispose);

      final portfolio = PortfolioStore(storage, feed);
      await portfolio.placeOrder(
        symbol: 'ITC',
        side: OrderSide.buy,
        rawQuantity: '10',
      );
      await portfolio.placeOrder(
        symbol: 'SBIN',
        side: OrderSide.buy,
        rawQuantity: '10',
      );

      // Push ITC up +₹20/share (+₹200) and SBIN down -₹10/share (-₹100)
      feed.emitManualTick('ITC', deltaPaise: 2000);
      feed.emitManualTick('SBIN', deltaPaise: -1000);

      var sorted = portfolio.sortedHoldings(
        field: HoldingsSortField.pnl,
        ascending: false,
      );
      expect(sorted.map((h) => h.symbol).toList(), ['ITC', 'SBIN']);

      // Verify exact aggregate sum matches sum of individual rows
      final summary = portfolio.computeSummary();
      var sumInvested = Money.zero;
      var sumCurrent = Money.zero;
      var sumPnl = Money.zero;
      for (final h in portfolio.holdings) {
        final ltp = feed.quote(h.symbol).ltp;
        sumInvested += h.invested;
        sumCurrent += h.currentValueAt(ltp);
        sumPnl += h.pnlAt(ltp);
      }
      expect(summary.totalInvested, equals(sumInvested));
      expect(summary.totalCurrentValue, equals(sumCurrent));
      expect(summary.totalPnl, equals(sumPnl));

      // Now SBIN surges +₹50/share -> net +₹400 > ITC +₹200 -> SBIN moves to top
      feed.emitManualTick('SBIN', deltaPaise: 5000);
      sorted = portfolio.sortedHoldings(
        field: HoldingsSortField.pnl,
        ascending: false,
      );
      expect(sorted.map((h) => h.symbol).toList(), ['SBIN', 'ITC']);
    });

    test('all 10 stocks exist in catalog', () {
      expect(StocksCatalog.all.length, 10);
      expect(
        StocksCatalog.symbols,
        containsAll([
          'RELIANCE',
          'TCS',
          'INFY',
          'HDFCBANK',
          'ICICIBANK',
          'SBIN',
          'ITC',
          'LT',
          'BHARTIARTL',
          'AXISBANK',
        ]),
      );
    });
  });
}
