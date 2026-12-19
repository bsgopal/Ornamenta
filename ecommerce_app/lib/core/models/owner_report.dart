import 'package:flutter/material.dart';
import '../product.dart';
import 'order.dart';

/// Filter state for slicing and dicing the owner reports dashboard.
class ReportFilter {
  final DateTimeRange? dateRange;
  final String? category;
  final String? purity;
  final OrderStatus? stage;
  final String? velocity; // 'All', 'Best Sellers', 'Moderate', 'Slow Moving', 'Dead Stock'
  final String? kaarigar;
  final String? stockStatus; // 'All', 'Healthy', 'Low Stock', 'Out of Stock'
  final String searchQuery;
  final bool isDesignWise;

  const ReportFilter({
    this.dateRange,
    this.category,
    this.purity,
    this.stage,
    this.velocity = 'All',
    this.kaarigar,
    this.stockStatus = 'All',
    this.searchQuery = '',
    this.isDesignWise = false,
  });

  ReportFilter copyWith({
    DateTimeRange? dateRange,
    String? category,
    String? purity,
    OrderStatus? stage,
    String? velocity,
    String? kaarigar,
    String? stockStatus,
    String? searchQuery,
    bool? isDesignWise,
    bool clearCategory = false,
    bool clearPurity = false,
    bool clearStage = false,
    bool clearKaarigar = false,
    bool clearDateRange = false,
  }) {
    return ReportFilter(
      dateRange: clearDateRange ? null : (dateRange ?? this.dateRange),
      category: clearCategory ? null : (category ?? this.category),
      purity: clearPurity ? null : (purity ?? this.purity),
      stage: clearStage ? null : (stage ?? this.stage),
      velocity: velocity ?? this.velocity,
      kaarigar: clearKaarigar ? null : (kaarigar ?? this.kaarigar),
      stockStatus: stockStatus ?? this.stockStatus,
      searchQuery: searchQuery ?? this.searchQuery,
      isDesignWise: isDesignWise ?? this.isDesignWise,
    );
  }
}

/// A line item in the Vault Stock report.
class StockReportItem {
  final Product product;
  final double grossWeight;
  final double netGoldWeight;
  final double stoneWeight;
  final String purity;
  final String huid;
  final String kaarigar;
  final int stock;
  final double estimatedVaultValue;
  final String healthStatus; // 'Healthy', 'Low Stock', 'Out of Stock'

  const StockReportItem({
    required this.product,
    required this.grossWeight,
    required this.netGoldWeight,
    required this.stoneWeight,
    required this.purity,
    required this.huid,
    required this.kaarigar,
    required this.stock,
    required this.estimatedVaultValue,
    required this.healthStatus,
  });
}

/// A line item in the Product Sales Velocity report (Best Sellers vs Less Sold).
class ProductSalesVelocityItem {
  final Product product;
  final int unitsSold;
  final double totalRevenue;
  final int currentStock;
  final double netGoldWeightSold;
  final String velocityRating; // 'Best Seller', 'Moderate', 'Slow Moving', 'Dead Stock'
  final DateTime? lastSoldAt;

  const ProductSalesVelocityItem({
    required this.product,
    required this.unitsSold,
    required this.totalRevenue,
    required this.currentStock,
    required this.netGoldWeightSold,
    required this.velocityRating,
    this.lastSoldAt,
  });
}

/// Design / Collection aggregation metric.
class DesignSalesMetric {
  final String designName;
  final String category;
  final int totalUnitsSold;
  final double totalRevenue;
  final int activeDesignsCount;

  const DesignSalesMetric({
    required this.designName,
    required this.category,
    required this.totalUnitsSold,
    required this.totalRevenue,
    required this.activeDesignsCount,
  });
}

/// Overall report aggregation model.
class OwnerReportAggregate {
  final int totalStockUnits;
  final double totalVaultValuationInr;
  final double totalGrossWeightGrams;
  final double totalNetGoldGrams;
  final int lowStockCount;
  final int outOfStockCount;
  final Map<OrderStatus, int> ordersByStage;
  final Map<OrderStatus, double> revenueByStage;
  final List<StockReportItem> stockItems;
  final List<ProductSalesVelocityItem> velocityItems;
  final List<DesignSalesMetric> designMetrics;

  const OwnerReportAggregate({
    required this.totalStockUnits,
    required this.totalVaultValuationInr,
    required this.totalGrossWeightGrams,
    required this.totalNetGoldGrams,
    required this.lowStockCount,
    required this.outOfStockCount,
    required this.ordersByStage,
    required this.revenueByStage,
    required this.stockItems,
    required this.velocityItems,
    required this.designMetrics,
  });
}
