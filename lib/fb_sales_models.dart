enum DeliveryType {
  local,
  courier;

  String get dbValue => name;

  static DeliveryType fromDb(String value) {
    return DeliveryType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => DeliveryType.local,
    );
  }
}

enum OrderStatus {
  pending,
  confirmed,
  shipped,
  delivered,
  retour;

  String get dbValue => name;

  String get labelAr {
    switch (this) {
      case OrderStatus.pending:
        return 'قيد التأكيد';
      case OrderStatus.confirmed:
        return 'مؤكدة';
      case OrderStatus.shipped:
        return 'مرسلة';
      case OrderStatus.delivered:
        return 'مسلّمة';
      case OrderStatus.retour:
        return 'روتور';
    }
  }

  static OrderStatus fromDb(String value) {
    return OrderStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => OrderStatus.pending,
    );
  }
}

class Product {
  final int? id;
  final String? barcode;
  final String name;
  final String category;
  final String variant;
  final String supplierName;
  final String? expiryDate;
  final String? imagePath;
  final String? imageSig;
  final double buyPrice;
  final double sellPrice;
  final double wholesalePrice;
  final int wholesaleMinQty;
  final int stockAvailable;
  final int stockReserved;
  final int minAlert;

  const Product({
    this.id,
    this.barcode,
    required this.name,
    required this.category,
    this.variant = '',
    this.supplierName = '',
    this.expiryDate,
    this.imagePath,
    this.imageSig,
    required this.buyPrice,
    required this.sellPrice,
    this.wholesalePrice = 0,
    this.wholesaleMinQty = 3,
    required this.stockAvailable,
    this.stockReserved = 0,
    this.minAlert = 3,
  });

  bool get isLowStock => stockAvailable <= minAlert;

  bool get isExpiringSoon {
    if (expiryDate == null || expiryDate!.trim().isEmpty) return false;
    final parsed = DateTime.tryParse(expiryDate!.trim());
    if (parsed == null) return false;
    return parsed.difference(DateTime.now()).inDays <= 60;
  }

  String get displayName =>
      variant.trim().isEmpty ? name : '$name (${variant.trim()})';

  double effectivePrice({bool isWholesale = false, int qty = 1}) {
    if (wholesalePrice > 0 && (isWholesale || qty >= wholesaleMinQty)) {
      return wholesalePrice;
    }
    return sellPrice;
  }

  Product copyWith({
    int? id,
    String? barcode,
    String? name,
    String? category,
    String? variant,
    String? supplierName,
    String? expiryDate,
    String? imagePath,
    String? imageSig,
    double? buyPrice,
    double? sellPrice,
    double? wholesalePrice,
    int? wholesaleMinQty,
    int? stockAvailable,
    int? stockReserved,
    int? minAlert,
  }) {
    return Product(
      id: id ?? this.id,
      barcode: barcode ?? this.barcode,
      name: name ?? this.name,
      category: category ?? this.category,
      variant: variant ?? this.variant,
      supplierName: supplierName ?? this.supplierName,
      expiryDate: expiryDate ?? this.expiryDate,
      imagePath: imagePath ?? this.imagePath,
      imageSig: imageSig ?? this.imageSig,
      buyPrice: buyPrice ?? this.buyPrice,
      sellPrice: sellPrice ?? this.sellPrice,
      wholesalePrice: wholesalePrice ?? this.wholesalePrice,
      wholesaleMinQty: wholesaleMinQty ?? this.wholesaleMinQty,
      stockAvailable: stockAvailable ?? this.stockAvailable,
      stockReserved: stockReserved ?? this.stockReserved,
      minAlert: minAlert ?? this.minAlert,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'barcode': (barcode != null && barcode!.trim().isNotEmpty)
          ? barcode!.trim()
          : null,
      'name': name,
      'category': category,
      'variant': variant,
      'supplier_name': supplierName,
      'expiry_date': (expiryDate != null && expiryDate!.trim().isNotEmpty)
          ? expiryDate!.trim()
          : null,
      'image_path': (imagePath != null && imagePath!.trim().isNotEmpty)
          ? imagePath!.trim()
          : null,
      'image_sig': imageSig,
      'buy_price': buyPrice,
      'sell_price': sellPrice,
      'wholesale_price': wholesalePrice,
      'wholesale_min_qty': wholesaleMinQty,
      'stock_available': stockAvailable,
      'stock_reserved': stockReserved,
      'min_alert': minAlert,
    };
  }

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'] as int?,
      barcode: map['barcode'] as String?,
      name: map['name'] as String,
      category: (map['category'] as String?) ?? '',
      variant: (map['variant'] as String?) ?? '',
      supplierName: (map['supplier_name'] as String?) ?? '',
      expiryDate: map['expiry_date'] as String?,
      imagePath: map['image_path'] as String?,
      imageSig: map['image_sig'] as String?,
      buyPrice: (map['buy_price'] as num).toDouble(),
      sellPrice: (map['sell_price'] as num).toDouble(),
      wholesalePrice: (map['wholesale_price'] as num?)?.toDouble() ?? 0,
      wholesaleMinQty: (map['wholesale_min_qty'] as int?) ?? 3,
      stockAvailable: map['stock_available'] as int,
      stockReserved: (map['stock_reserved'] as int?) ?? 0,
      minAlert: (map['min_alert'] as int?) ?? 3,
    );
  }
}

class OrderItem {
  final int? id;
  final int? orderId;
  final int? productId;
  final String? productName;
  final int quantity;
  final double unitBuyPrice;
  final double unitSellPrice;

  const OrderItem({
    this.id,
    this.orderId,
    this.productId,
    this.productName,
    required this.quantity,
    required this.unitBuyPrice,
    required this.unitSellPrice,
  });

  double get lineTotal => quantity * unitSellPrice;
  double get lineCost => quantity * unitBuyPrice;

  OrderItem copyWithOrderId(int orderId) => copyWith(orderId: orderId);

  OrderItem copyWith({
    int? id,
    int? orderId,
    int? productId,
    String? productName,
    int? quantity,
    double? unitBuyPrice,
    double? unitSellPrice,
  }) {
    return OrderItem(
      id: id ?? this.id,
      orderId: orderId ?? this.orderId,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      quantity: quantity ?? this.quantity,
      unitBuyPrice: unitBuyPrice ?? this.unitBuyPrice,
      unitSellPrice: unitSellPrice ?? this.unitSellPrice,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      if (orderId != null) 'order_id': orderId,
      'product_id': productId,
      'custom_name': productId == null ? productName : null,
      'quantity': quantity,
      'unit_buy_price': unitBuyPrice,
      'unit_sell_price': unitSellPrice,
    };
  }

  factory OrderItem.fromMap(Map<String, dynamic> map) {
    return OrderItem(
      id: map['id'] as int?,
      orderId: map['order_id'] as int?,
      productId: map['product_id'] as int?,
      productName:
          (map['product_name'] as String?) ?? (map['custom_name'] as String?),
      quantity: map['quantity'] as int,
      unitBuyPrice: (map['unit_buy_price'] as num).toDouble(),
      unitSellPrice: (map['unit_sell_price'] as num).toDouble(),
    );
  }
}

class SalesOrder {
  final int? id;
  final String customerName;
  final String phone;
  final String wilaya;
  final DeliveryType deliveryType;
  final String courierName;
  final String trackingCode;
  final double deliveryFee;
  final double discountAmount;
  final bool freeDelivery;
  final bool isCodCollected;
  final String? codCollectedAt;
  final String paymentMethod;
  final double retourCost;
  final OrderStatus status;
  final double totalAmount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<OrderItem> items;

  const SalesOrder({
    this.id,
    required this.customerName,
    required this.phone,
    required this.wilaya,
    required this.deliveryType,
    this.courierName = '',
    this.trackingCode = '',
    this.deliveryFee = 0,
    this.discountAmount = 0,
    this.freeDelivery = false,
    this.isCodCollected = false,
    this.codCollectedAt,
    this.paymentMethod = 'cash',
    this.retourCost = 0,
    this.status = OrderStatus.pending,
    required this.totalAmount,
    required this.createdAt,
    required this.updatedAt,
    this.items = const [],
  });

  bool get isPendingOver24h =>
      status == OrderStatus.pending &&
      DateTime.now().difference(createdAt).inHours >= 24;

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'customer_name': customerName,
      'phone': phone,
      'wilaya': wilaya,
      'delivery_type': deliveryType.dbValue,
      'courier_name': courierName,
      'tracking_code': trackingCode,
      'delivery_fee': deliveryFee,
      'discount_amount': discountAmount,
      'free_delivery': freeDelivery ? 1 : 0,
      'is_cod_collected': isCodCollected ? 1 : 0,
      'cod_collected_at': codCollectedAt,
      'payment_method': paymentMethod,
      'retour_cost': retourCost,
      'status': status.dbValue,
      'total_amount': totalAmount,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory SalesOrder.fromMap(
    Map<String, dynamic> map, {
    List<OrderItem> items = const [],
  }) {
    return SalesOrder(
      id: map['id'] as int?,
      customerName: map['customer_name'] as String,
      phone: map['phone'] as String,
      wilaya: map['wilaya'] as String,
      deliveryType: DeliveryType.fromDb(map['delivery_type'] as String),
      courierName: (map['courier_name'] as String?) ?? '',
      trackingCode: (map['tracking_code'] as String?) ?? '',
      deliveryFee: (map['delivery_fee'] as num?)?.toDouble() ?? 0,
      discountAmount: (map['discount_amount'] as num?)?.toDouble() ?? 0,
      freeDelivery: ((map['free_delivery'] as int?) ?? 0) == 1,
      isCodCollected: ((map['is_cod_collected'] as int?) ?? 0) == 1,
      codCollectedAt: map['cod_collected_at'] as String?,
      paymentMethod: (map['payment_method'] as String?) ?? 'cash',
      retourCost: (map['retour_cost'] as num?)?.toDouble() ?? 0,
      status: OrderStatus.fromDb(map['status'] as String),
      totalAmount: (map['total_amount'] as num).toDouble(),
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      items: items,
    );
  }
}

class Expense {
  final int? id;
  final String title;
  final String category;
  final double amount;
  final DateTime date;

  const Expense({
    this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.date,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'category': category,
      'amount': amount,
      'date': date.toIso8601String(),
    };
  }

  factory Expense.fromMap(Map<String, dynamic> map) {
    return Expense(
      id: map['id'] as int?,
      title: map['title'] as String,
      category: map['category'] as String,
      amount: (map['amount'] as num).toDouble(),
      date: DateTime.parse(map['date'] as String),
    );
  }
}

class ProfitSummary {
  final double deliveredSales;
  final double deliveredGoodsCost;
  final double totalRetourCost;
  final double totalExpenses;
  final int deliveredCount;
  final int retourCount;
  final double collectedCash;
  final double pendingCodCash;

  const ProfitSummary({
    required this.deliveredSales,
    required this.deliveredGoodsCost,
    required this.totalRetourCost,
    required this.totalExpenses,
    required this.deliveredCount,
    required this.retourCount,
    this.collectedCash = 0,
    this.pendingCodCash = 0,
  });

  double get netProfit =>
      deliveredSales - deliveredGoodsCost - totalRetourCost - totalExpenses;

  double get retourRatePercent {
    final totalCompleted = deliveredCount + retourCount;
    if (totalCompleted == 0) return 0;
    return (retourCount / totalCompleted) * 100;
  }
}

class CustomerHistory {
  final int totalOrders;
  final int deliveredCount;
  final int retourCount;

  const CustomerHistory({
    required this.totalOrders,
    required this.deliveredCount,
    required this.retourCount,
  });
}

class CustomerSummary {
  final String customerName;
  final String phone;
  final String wilaya;
  final int totalOrders;
  final int deliveredCount;
  final int retourCount;
  final double totalSpent;
  final bool isBlacklisted;

  const CustomerSummary({
    required this.customerName,
    required this.phone,
    required this.wilaya,
    required this.totalOrders,
    required this.deliveredCount,
    required this.retourCount,
    required this.totalSpent,
    this.isBlacklisted = false,
  });

  bool get isVip => deliveredCount >= 3 || totalSpent >= 10000;
}

class StockMovement {
  final int? id;
  final int productId;
  final String productName;
  final int changeQty;
  final String reason;
  final String notes;
  final DateTime createdAt;

  const StockMovement({
    this.id,
    required this.productId,
    required this.productName,
    required this.changeQty,
    required this.reason,
    this.notes = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'product_id': productId,
        'product_name': productName,
        'change_qty': changeQty,
        'reason': reason,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory StockMovement.fromMap(Map<String, dynamic> map) => StockMovement(
        id: map['id'] as int?,
        productId: map['product_id'] as int,
        productName: (map['product_name'] as String?) ?? '',
        changeQty: map['change_qty'] as int,
        reason: (map['reason'] as String?) ?? '',
        notes: (map['notes'] as String?) ?? '',
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}

class DebtRecord {
  final int? id;
  final String personName;
  final String phone;
  final String type;
  final double totalAmount;
  final double paidAmount;
  final String notes;
  final DateTime createdAt;

  const DebtRecord({
    this.id,
    required this.personName,
    this.phone = '',
    required this.type,
    required this.totalAmount,
    this.paidAmount = 0,
    this.notes = '',
    required this.createdAt,
  });

  double get remaining => (totalAmount - paidAmount).clamp(0, double.infinity);

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'person_name': personName,
        'phone': phone,
        'type': type,
        'total_amount': totalAmount,
        'paid_amount': paidAmount,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory DebtRecord.fromMap(Map<String, dynamic> map) => DebtRecord(
        id: map['id'] as int?,
        personName: map['person_name'] as String,
        phone: (map['phone'] as String?) ?? '',
        type: map['type'] as String,
        totalAmount: (map['total_amount'] as num).toDouble(),
        paidAmount: (map['paid_amount'] as num?)?.toDouble() ?? 0,
        notes: (map['notes'] as String?) ?? '',
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}

class BundleItem {
  final int productId;
  final String productName;
  final int quantity;
  final double unitBuyPrice;

  const BundleItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitBuyPrice,
  });
}

class ProductBundle {
  final int? id;
  final String name;
  final double bundlePrice;
  final List<BundleItem> items;

  const ProductBundle({
    this.id,
    required this.name,
    required this.bundlePrice,
    this.items = const [],
  });
}

class CashClosure {
  final int? id;
  final DateTime date;
  final double expectedCash;
  final double actualCash;
  final double personalWithdrawal;
  final String notes;

  const CashClosure({
    this.id,
    required this.date,
    required this.expectedCash,
    required this.actualCash,
    this.personalWithdrawal = 0,
    this.notes = '',
  });

  double get difference => actualCash - (expectedCash - personalWithdrawal);

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'date': date.toIso8601String(),
        'expected_cash': expectedCash,
        'actual_cash': actualCash,
        'personal_withdrawal': personalWithdrawal,
        'notes': notes,
      };

  factory CashClosure.fromMap(Map<String, dynamic> map) => CashClosure(
        id: map['id'] as int?,
        date: DateTime.parse(map['date'] as String),
        expectedCash: (map['expected_cash'] as num).toDouble(),
        actualCash: (map['actual_cash'] as num).toDouble(),
        personalWithdrawal:
            (map['personal_withdrawal'] as num?)?.toDouble() ?? 0,
        notes: (map['notes'] as String?) ?? '',
      );
}


class FollowUpCustomer {
  final String customerName;
  final String phone;
  final String wilaya;
  final DateTime lastDeliveredAt;
  final String lastItemsSummary;
  final int daysSinceDelivery;

  const FollowUpCustomer({
    required this.customerName,
    required this.phone,
    required this.wilaya,
    required this.lastDeliveredAt,
    required this.lastItemsSummary,
    required this.daysSinceDelivery,
  });
}

class InventoryValuation {
  final double totalCostValue;
  final double totalRetailValue;
  final int totalUnits;

  const InventoryValuation({
    required this.totalCostValue,
    required this.totalRetailValue,
    required this.totalUnits,
  });

  double get expectedMargin => totalRetailValue - totalCostValue;
}
