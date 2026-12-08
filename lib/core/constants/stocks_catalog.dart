import '../money/money.dart';

class StockDefinition {
  const StockDefinition({
    required this.symbol,
    required this.companyName,
    required this.sector,
    required this.startingPrice,
  });

  final String symbol;
  final String companyName;
  final String sector;
  final Money startingPrice;
}

/// The 10 NSE stocks used consistently across the entire application.
class StocksCatalog {
  StocksCatalog._();

  static const List<StockDefinition> all = [
    StockDefinition(
      symbol: 'RELIANCE',
      companyName: 'Reliance Industries Ltd.',
      sector: 'Energy & Retail',
      startingPrice: Money(128550), // ₹1,285.50
    ),
    StockDefinition(
      symbol: 'TCS',
      companyName: 'Tata Consultancy Services Ltd.',
      sector: 'IT Services',
      startingPrice: Money(412075), // ₹4,120.75
    ),
    StockDefinition(
      symbol: 'INFY',
      companyName: 'Infosys Ltd.',
      sector: 'IT Services',
      startingPrice: Money(186520), // ₹1,865.20
    ),
    StockDefinition(
      symbol: 'HDFCBANK',
      companyName: 'HDFC Bank Ltd.',
      sector: 'Banking',
      startingPrice: Money(174280), // ₹1,742.80
    ),
    StockDefinition(
      symbol: 'ICICIBANK',
      companyName: 'ICICI Bank Ltd.',
      sector: 'Banking',
      startingPrice: Money(129840), // ₹1,298.40
    ),
    StockDefinition(
      symbol: 'SBIN',
      companyName: 'State Bank of India',
      sector: 'Banking',
      startingPrice: Money(83265), // ₹832.65
    ),
    StockDefinition(
      symbol: 'ITC',
      companyName: 'ITC Ltd.',
      sector: 'FMCG',
      startingPrice: Money(47890), // ₹478.90
    ),
    StockDefinition(
      symbol: 'LT',
      companyName: 'Larsen & Toubro Ltd.',
      sector: 'Infrastructure',
      startingPrice: Money(364510), // ₹3,645.10
    ),
    StockDefinition(
      symbol: 'BHARTIARTL',
      companyName: 'Bharti Airtel Ltd.',
      sector: 'Telecom',
      startingPrice: Money(162435), // ₹1,624.35
    ),
    StockDefinition(
      symbol: 'AXISBANK',
      companyName: 'Axis Bank Ltd.',
      sector: 'Banking',
      startingPrice: Money(116850), // ₹1,168.50
    ),
  ];

  static final Map<String, StockDefinition> bySymbol = {
    for (final stock in all) stock.symbol: stock,
  };

  static final List<String> symbols = [
    for (final stock in all) stock.symbol,
  ];

  static StockDefinition? find(String symbol) => bySymbol[symbol];
}
