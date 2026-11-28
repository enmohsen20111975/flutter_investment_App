// Unit tests for portfolio deduplication and multi-lot aggregation.

import 'package:flutter_test/flutter_test.dart';
import 'package:investment_assistant/models/portfolio.dart';

PortfolioPosition _pos({
  String id = '',
  String symbol = 'COMI',
  int shares = 0,
  double avgCost = 0,
  double costBasis = 0,
  double? currentPrice,
  String priceStatus = 'unavailable',
  double? marketValue,
  String? sector,
}) {
  return PortfolioPosition(
    id: id,
    stockSymbol: symbol,
    stockName: symbol,
    shares: shares,
    avgCost: avgCost,
    costBasis: costBasis > 0 ? costBasis : shares * avgCost,
    currentPrice: currentPrice,
    priceStatus: priceStatus,
    marketValue: marketValue,
    sector: sector,
  );
}

void main() {
  group('dedupePositionsById', () {
    test('removes entries with duplicate non-empty ids', () {
      final positions = [
        _pos(id: 'a', symbol: 'COMI', shares: 10, avgCost: 5),
        _pos(id: 'a', symbol: 'COMI', shares: 10, avgCost: 5),
        _pos(id: 'b', symbol: 'ETEL', shares: 5, avgCost: 8),
      ];
      final result = dedupePositionsById(positions);
      expect(result.length, 2);
      expect(result.first.id, 'a');
      expect(result[1].id, 'b');
    });

    test('keeps entries with empty ids (no dedup possible)', () {
      final positions = [
        _pos(id: '', symbol: 'COMI', shares: 10, avgCost: 5),
        _pos(id: '', symbol: 'COMI', shares: 10, avgCost: 5),
      ];
      final result = dedupePositionsById(positions);
      expect(result.length, 2);
    });
  });

  group('PortfolioResponse.fromJson deduplication', () {
    test('deduplicates identical positions by id', () {
      final json = {
        'success': true,
        'data': {
          'portfolio': {
            'positions': [
              {'id': '1', 'stock_ticker': 'COMI', 'shares': 10, 'avg_buy_price': 5},
              {'id': '1', 'stock_ticker': 'COMI', 'shares': 10, 'avg_buy_price': 5},
              {'id': '2', 'stock_ticker': 'ETEL', 'shares': 5, 'avg_buy_price': 8},
            ],
          },
        },
      };
      final response = PortfolioResponse.fromJson(json);
      expect(response.positions.length, 2);
      expect(response.positions.map((p) => p.id).toList(), ['1', '2']);
    });
  });

  group('aggregateBySymbol', () {
    test('aggregates multiple lots of the same ticker with weighted average',
        () {
      final positions = [
        _pos(id: '1', symbol: 'comi', shares: 10, avgCost: 5, costBasis: 50),
        _pos(id: '2', symbol: 'COMI', shares: 10, avgCost: 7, costBasis: 70),
      ];
      final aggregated = aggregateBySymbol(positions);
      expect(aggregated.length, 1);
      final agg = aggregated.single;
      expect(agg.stockSymbol, 'comi');
      expect(agg.totalShares, 20);
      expect(agg.totalCost, 120);
      expect(agg.weightedAvgCost, 6.0);
      expect(agg.lotCount, 2);
      expect(agg.lots.length, 2);
    });

    test('groups different tickers separately', () {
      final positions = [
        _pos(id: '1', symbol: 'COMI', shares: 10, avgCost: 5),
        _pos(id: '2', symbol: 'ETEL', shares: 5, avgCost: 8),
        _pos(id: '3', symbol: 'COMI', shares: 5, avgCost: 9),
      ];
      final aggregated = aggregateBySymbol(positions);
      expect(aggregated.length, 2);
      final comi = aggregated.firstWhere((a) => a.stockSymbol == 'COMI');
      expect(comi.totalShares, 15);
      expect(comi.totalCost, 95);
      expect(comi.weightedAvgCost, closeTo(95 / 15, 1e-9));
      expect(comi.lotCount, 2);
    });

    test('handles zero shares without division errors', () {
      final positions = [
        _pos(id: '1', symbol: 'COMI', shares: 0, avgCost: 0, costBasis: 0),
      ];
      final aggregated = aggregateBySymbol(positions);
      expect(aggregated.single.weightedAvgCost, 0);
      expect(aggregated.single.totalShares, 0);
    });

    test('computes market value and pnl from current price', () {
      final positions = [
        _pos(id: '1', symbol: 'COMI', shares: 10, avgCost: 5, costBasis: 50,
            currentPrice: 8, priceStatus: 'real'),
      ];
      final agg = aggregateBySymbol(positions).single;
      expect(agg.marketValue, 80);
      expect(agg.unrealizedPnl, 30);
      expect(agg.unrealizedPnlPercent, closeTo(60.0, 1e-9));
    });
  });
}