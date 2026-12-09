import 'package:flutter/material.dart';

import 'app.dart';
import 'data/services/market_feed.dart';
import 'data/services/storage_service.dart';
import 'data/stores/portfolio_store.dart';
import 'data/stores/watchlist_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = await StorageService.create();
  final marketFeed = MarketFeed();
  final watchlistStore = WatchlistStore(storage);
  final portfolioStore = PortfolioStore(storage, marketFeed);

  runApp(
    Zero21TradingApp(
      marketFeed: marketFeed,
      watchlistStore: watchlistStore,
      portfolioStore: portfolioStore,
    ),
  );
}
