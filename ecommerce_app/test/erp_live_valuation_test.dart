import 'package:flutter_test/flutter_test.dart';

import 'package:ecommerce_app/core/models/erp_models.dart';
import 'package:ecommerce_app/core/store/erp_store.dart';

void main() {
  test('latestRateFor uses the newest exact metal and purity rate', () {
    final store = ErpStore()
      ..goldRates.addAll([
        GoldRateMatrixEntry(
          id: 'older',
          metal: 'Gold',
          karat: '22K',
          ratePerGram: 14000,
          effectiveAt: DateTime(2026, 3, 10),
        ),
        GoldRateMatrixEntry(
          id: 'newer-other-purity',
          metal: 'Gold',
          karat: '24K',
          ratePerGram: 16000,
          effectiveAt: DateTime(2026, 3, 12),
        ),
        GoldRateMatrixEntry(
          id: 'newer-exact',
          metal: 'Gold',
          karat: '22K',
          ratePerGram: 14500,
          effectiveAt: DateTime(2026, 3, 11),
        ),
      ]);

    expect(store.latestRateFor(' gold ', '22k'), 14500);
  });

  test('current stock valuation recalculates from live rate and charges', () {
    final store = ErpStore()
      ..goldRates.add(
        GoldRateMatrixEntry(
          id: 'today',
          metal: 'Gold',
          karat: '22K',
          ratePerGram: 1000,
          effectiveAt: DateTime(2026, 3, 12),
        ),
      );
    final row = ErpStockRowModel(
      id: 'product-1',
      sku: 'RING-1',
      name: 'Gold Ring',
      metal: 'Gold',
      purity: '22K',
      netWeightGrams: 10,
      wastagePercent: 10,
      makingChargeKind: 'per_gram',
      makingChargeValue: 20,
      stoneValue: 100,
      createdAt: DateTime(2026, 3, 12),
    );

    expect(store.currentStockValuation(row), 11300);
  });
}
