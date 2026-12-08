/// Immutable user-managed watchlist containing an ordered list of stock symbols.
class Watchlist {
  Watchlist({
    required this.id,
    required this.name,
    required List<String> symbols,
  }) : symbols = List.unmodifiable(symbols);

  final String id;
  final String name;
  final List<String> symbols;

  Watchlist copyWith({
    String? name,
    List<String>? symbols,
  }) {
    return Watchlist(
      id: id,
      name: name ?? this.name,
      symbols: symbols ?? this.symbols,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'symbols': symbols,
      };

  factory Watchlist.fromJson(Map<String, dynamic> json) {
    final rawSymbols = json['symbols'];
    return Watchlist(
      id: json['id'] as String,
      name: json['name'] as String,
      symbols: rawSymbols is List
          ? rawSymbols.whereType<String>().toList()
          : const [],
    );
  }
}
