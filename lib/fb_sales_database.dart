import 'dart:convert';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'fb_sales_models.dart';
import 'wilayas_data.dart';

class WilayaStat {
  final String wilaya;
  final int totalOrders;
  final int deliveredCount;
  final int retourCount;

  const WilayaStat({
    required this.wilaya,
    required this.totalOrders,
    required this.deliveredCount,
    required this.retourCount,
  });

  double get retourRatePercent {
    final completed = deliveredCount + retourCount;
    if (completed == 0) return 0;
    return (retourCount / completed) * 100;
  }
}

class ProductPerformanceStat {
  final String productName;
  final int soldQty;
  final int retourQty;
  final double revenue;
  final double profit;

  const ProductPerformanceStat({
    required this.productName,
    required this.soldQty,
    required this.retourQty,
    required this.revenue,
    required this.profit,
  });
}

class WilayaRate {
  final int code;
  final String name;
  final double homeFee;
  final double deskFee;

  const WilayaRate({
    required this.code,
    required this.name,
    required this.homeFee,
    required this.deskFee,
  });

  String get displayName => '${code.toString().padLeft(2, '0')} - $name';
}

class FbSalesDatabase {
  FbSalesDatabase._();
  static final FbSalesDatabase instance = FbSalesDatabase._();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase('fb_sales_pos.db');
    return _database!;
  }

  Future<Database> _initDatabase(String fileName) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, fileName);

    return openDatabase(
      path,
      version: 8,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        barcode TEXT,
        name TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT '',
        variant TEXT NOT NULL DEFAULT '',
        supplier_name TEXT NOT NULL DEFAULT '',
        expiry_date TEXT,
        image_path TEXT,
        image_sig TEXT,
        buy_price REAL NOT NULL DEFAULT 0,
        sell_price REAL NOT NULL DEFAULT 0,
        wholesale_price REAL NOT NULL DEFAULT 0,
        wholesale_min_qty INTEGER NOT NULL DEFAULT 3,
        stock_available INTEGER NOT NULL DEFAULT 0,
        stock_reserved INTEGER NOT NULL DEFAULT 0,
        min_alert INTEGER NOT NULL DEFAULT 3
      )
    ''');

    await db.execute('''
      CREATE TABLE orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_name TEXT NOT NULL,
        phone TEXT NOT NULL,
        wilaya TEXT NOT NULL,
        delivery_type TEXT NOT NULL,
        courier_name TEXT NOT NULL DEFAULT '',
        tracking_code TEXT NOT NULL DEFAULT '',
        delivery_fee REAL NOT NULL DEFAULT 0,
        discount_amount REAL NOT NULL DEFAULT 0,
        free_delivery INTEGER NOT NULL DEFAULT 0,
        is_cod_collected INTEGER NOT NULL DEFAULT 0,
        cod_collected_at TEXT,
        payment_method TEXT NOT NULL DEFAULT 'cash',
        retour_cost REAL NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'pending',
        total_amount REAL NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id INTEGER NOT NULL,
        product_id INTEGER,
        custom_name TEXT,
        quantity INTEGER NOT NULL,
        unit_buy_price REAL NOT NULL,
        unit_sell_price REAL NOT NULL,
        FOREIGN KEY (order_id) REFERENCES orders (id) ON DELETE CASCADE,
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'ads',
        amount REAL NOT NULL,
        date TEXT NOT NULL
      )
    ''');

    await _createV3Tables(db);
    await _createV7Tables(db);
    await _seedWilayaRates(db);
    await _seedQuickReplies(db);
    await _seedInitialProducts(db);

    await db.execute('CREATE INDEX idx_products_barcode ON products(barcode)');
    await db.execute('CREATE INDEX idx_orders_status ON orders(status)');
    await db.execute('CREATE INDEX idx_orders_wilaya ON orders(wilaya)');
    await db.execute('CREATE INDEX idx_orders_phone ON orders(phone)');
    await db.execute('CREATE INDEX idx_order_items_order ON order_items(order_id)');
  }

  Future<void> _createV3Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS wilaya_rates (
        code INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        home_fee REAL NOT NULL,
        desk_fee REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS debts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        person_name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        type TEXT NOT NULL,
        total_amount REAL NOT NULL,
        paid_amount REAL NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS bundles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        bundle_price REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS bundle_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bundle_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        quantity INTEGER NOT NULL,
        FOREIGN KEY (bundle_id) REFERENCES bundles (id) ON DELETE CASCADE,
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cash_closures (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        expected_cash REAL NOT NULL,
        actual_cash REAL NOT NULL,
        personal_withdrawal REAL NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS quick_replies (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        body TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }


  Future<void> _createV7Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        supplier_name TEXT NOT NULL,
        total_amount REAL NOT NULL DEFAULT 0,
        is_credit INTEGER NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS stock_movements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        change_qty INTEGER NOT NULL,
        reason TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS blacklisted_phones (
        phone TEXT PRIMARY KEY,
        reason TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
    for (final idxSql in [
      'CREATE INDEX IF NOT EXISTS idx_orders_phone ON orders(phone)',
      'CREATE INDEX IF NOT EXISTS idx_orders_status ON orders(status)',
      'CREATE INDEX IF NOT EXISTS idx_products_barcode ON products(barcode)',
      'CREATE INDEX IF NOT EXISTS idx_stock_movements_pid ON stock_movements(product_id)',
    ]) {
      await db.execute(idxSql);
    }
  }

  Future<void> _seedWilayaRates(Database db) async {
    for (final w in algerianWilayas) {
      await db.insert(
        'wilaya_rates',
        {
          'code': w.code,
          'name': w.name,
          'home_fee': w.defaultHomeFee,
          'desk_fee': w.defaultDeskFee,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }


  Future<void> _seedInitialProducts(Database db) async {
    final existing = await db.query(
      'products',
      where: 'barcode = ?',
      whereArgs: ['6902365656646'],
      limit: 1,
    );
    if (existing.isEmpty) {
      await db.insert('products', {
        'barcode': '6902365656646',
        'name': 'با بي فوت',
        'category': 'أطفال / ألعاب',
        'variant': '920-354',
        'supplier_name': '',
        'buy_price': 0.0,
        'sell_price': 0.0,
        'stock_available': 1,
        'stock_reserved': 0,
        'min_alert': 2,
      });
    }
  }

  Future<void> _seedQuickReplies(Database db) async {
    final count = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM quick_replies'),
        ) ??
        0;
    if (count > 0) return;

    final defaults = [
      {
        'title': 'طلب معلومات التوصيل',
        'body': 'مرحباً بكم في صفحة La bella! لإرسال طلبيتكم يرجى تزويدنا بالاسم الكامل، رقم الهاتف، والولاية.',
      },
      {
        'title': 'تأكيد إرسال الطلبية',
        'body': 'تم تأكيد طلبيتكم من متجر LA BELLA بنجاح وسيتم إرسالها قريباً. يرجى إبقاء الهاتف متاحاً عند اتصال الموزع.',
      },
      {
        'title': 'معلومات المحل بالعلمة',
        'body': 'متجر LA BELLA By El Pedri متواجد في شارع دبي، العلمة. الهاتف / واتساب: 0550315154.',
      },
    ];
    for (final d in defaults) {
      await db.insert('quick_replies', d);
    }
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE products ADD COLUMN barcode TEXT');
      await db.execute('ALTER TABLE order_items ADD COLUMN custom_name TEXT');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_products_barcode ON products(barcode)',
      );
    }
    if (oldVersion < 3) {
      await db.execute(
        "ALTER TABLE products ADD COLUMN variant TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE products ADD COLUMN supplier_name TEXT NOT NULL DEFAULT ''",
      );
      await db.execute('ALTER TABLE products ADD COLUMN expiry_date TEXT');
      await db.execute('ALTER TABLE products ADD COLUMN image_path TEXT');
      await _createV3Tables(db);
      await _seedWilayaRates(db);
      await _seedQuickReplies(db);
    await _seedInitialProducts(db);
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_orders_phone ON orders(phone)',
      );
    }
    if (oldVersion < 4) {
      await db.execute(
        "ALTER TABLE orders ADD COLUMN tracking_code TEXT NOT NULL DEFAULT ''",
      );
    }
    if (oldVersion < 5) {
      await _seedInitialProducts(db);
    }
    if (oldVersion < 6) {
      await db.execute('ALTER TABLE products ADD COLUMN image_sig TEXT');
    }

    if (oldVersion < 7) {
      for (final sql in [
        'ALTER TABLE products ADD COLUMN wholesale_price REAL NOT NULL DEFAULT 0',
        'ALTER TABLE products ADD COLUMN wholesale_min_qty INTEGER NOT NULL DEFAULT 3',
        'ALTER TABLE orders ADD COLUMN discount_amount REAL NOT NULL DEFAULT 0',
        'ALTER TABLE orders ADD COLUMN free_delivery INTEGER NOT NULL DEFAULT 0',
        'ALTER TABLE orders ADD COLUMN is_cod_collected INTEGER NOT NULL DEFAULT 0',
        'ALTER TABLE orders ADD COLUMN cod_collected_at TEXT',
      ]) {
        try {
          await db.execute(sql);
        } catch (_) {}
      }
      await _createV7Tables(db);
    }
    if (oldVersion < 8) {
      try {
        await db.execute("ALTER TABLE orders ADD COLUMN payment_method TEXT NOT NULL DEFAULT 'cash'");
      } catch (_) {}
      await _createV7Tables(db);
    }

  }

  // ==================== BADGE COUNTS ====================

  Future<int> getPendingOrdersCount() async {
    final db = await database;
    return Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM orders WHERE status = 'pending'",
          ),
        ) ??
        0;
  }

  Future<int> getStockAlertsCount() async {
    final products = await getAllProducts();
    return products.where((p) => p.isLowStock || p.isExpiringSoon).length;
  }

  // ==================== PRODUCTS ====================

  Future<int> insertProduct(Product product) async {
    final db = await database;
    return db.insert('products', product.toMap());
  }

  Future<List<Product>> getAllProducts() async {
    final db = await database;
    final rows = await db.query('products', orderBy: 'name ASC');
    return rows.map(Product.fromMap).toList();
  }

  Future<Product?> getProductByBarcode(String barcode) async {
    final clean = barcode.trim();
    if (clean.isEmpty) return null;
    final db = await database;
    final noLeadingZero = clean.replaceFirst(RegExp(r'^0+'), '');
    final withLeadingZero = clean.startsWith('0') ? clean : '0$clean';
    final rows = await db.query(
      'products',
      where: 'barcode = ? OR barcode = ? OR barcode = ?',
      whereArgs: [clean, noLeadingZero, withLeadingZero],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Product.fromMap(rows.first);
  }

  Future<int> updateProduct(Product product) async {
    final db = await database;
    return db.update(
      'products',
      product.toMap(),
      where: 'id = ?',
      whereArgs: [product.id],
    );
  }

  // ==================== ORDERS & DIRECT POS ====================

  Future<int> createOrder(SalesOrder order) async {
    final db = await database;
    return db.transaction((txn) async {
      final orderId = await txn.insert('orders', order.toMap());
      for (final item in order.items) {
        await txn.insert(
          'order_items',
          item.copyWithOrderId(orderId).toMap(),
        );
      }
      return orderId;
    });
  }

  Future<void> updateOrder(SalesOrder order) async {
    if (order.id == null) return;
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'orders',
        order.toMap(),
        where: 'id = ?',
        whereArgs: [order.id],
      );
      await txn.delete(
        'order_items',
        where: 'order_id = ?',
        whereArgs: [order.id],
      );
      for (final item in order.items) {
        await txn.insert(
          'order_items',
          item.copyWithOrderId(order.id!).toMap(),
        );
      }
    });
  }

  Future<int> createDirectPosSale(
    List<OrderItem> items, {
    double discountAmount = 0,
    String paymentMethod = 'cash',
  }) async {
    final db = await database;
    final now = DateTime.now();
    final subtotal = items.fold<double>(0, (s, i) => s + i.lineTotal);
    final total = (subtotal - discountAmount).clamp(0, double.infinity).toDouble();

    return db.transaction((txn) async {
      final orderId = await txn.insert('orders', {
        'customer_name': 'زبون المحل (كاشير)',
        'phone': '-',
        'wilaya': '19 - سطيف (العلمة)',
        'delivery_type': DeliveryType.local.dbValue,
        'courier_name': 'مباشر',
        'tracking_code': '',
        'delivery_fee': 0,
        'discount_amount': discountAmount,
        'payment_method': paymentMethod,
        'retour_cost': 0,
        'status': OrderStatus.delivered.dbValue,
        'total_amount': total,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });

      for (final item in items) {
        await txn.insert(
          'order_items',
          item.copyWithOrderId(orderId).toMap(),
        );
        if (item.productId != null) {
          final updated = await txn.rawUpdate(
            '''
            UPDATE products
            SET stock_available = stock_available - ?
            WHERE id = ? AND stock_available >= ?
            ''',
            [item.quantity, item.productId, item.quantity],
          );
          if (updated == 0) {
            throw StateError('الكمية غير كافية للمنتج #${item.productId}');
          }
          await txn.insert('stock_movements', {
            'product_id': item.productId,
            'product_name': item.productName ?? 'منتج',
            'change_qty': -item.quantity,
            'reason': 'بيع كاشير مباشر (#$orderId)',
            'notes': '',
            'created_at': now.toIso8601String(),
          });
        }
      }
      return orderId;
    });
  }

  Future<CustomerHistory> getCustomerHistoryByPhone(String phone) async {
    final clean = phone.replaceAll(RegExp(r'\s+'), '');
    if (clean.length < 8) {
      return const CustomerHistory(totalOrders: 0, deliveredCount: 0, retourCount: 0);
    }
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT
        COUNT(*) AS total,
        SUM(CASE WHEN status = 'delivered' THEN 1 ELSE 0 END) AS delivered_cnt,
        SUM(CASE WHEN status = 'retour' THEN 1 ELSE 0 END) AS retour_cnt
      FROM orders
      WHERE REPLACE(phone, ' ', '') = ?
      ''',
      [clean],
    );
    final r = rows.first;
    return CustomerHistory(
      totalOrders: (r['total'] as int?) ?? 0,
      deliveredCount: (r['delivered_cnt'] as int?) ?? 0,
      retourCount: (r['retour_cnt'] as int?) ?? 0,
    );
  }

  Future<void> updateOrderStatus({
    required int orderId,
    required OrderStatus newStatus,
    double? retourCost,
    String? trackingCode,
  }) async {
    final db = await database;

    await db.transaction((txn) async {
      final orderRows = await txn.query(
        'orders',
        where: 'id = ?',
        whereArgs: [orderId],
        limit: 1,
      );
      if (orderRows.isEmpty) {
        throw StateError('Order #$orderId not found');
      }

      final currentStatus = OrderStatus.fromDb(orderRows.first['status'] as String);
      if (currentStatus == newStatus) return;

      if (currentStatus == OrderStatus.delivered ||
          currentStatus == OrderStatus.retour) {
        throw StateError(
          'Cannot change status from final state ${currentStatus.name}',
        );
      }

      final itemRows = await txn.query(
        'order_items',
        where: 'order_id = ?',
        whereArgs: [orderId],
      );

      if (newStatus == OrderStatus.shipped &&
          (currentStatus == OrderStatus.pending ||
              currentStatus == OrderStatus.confirmed)) {
        for (final row in itemRows) {
          final productId = row['product_id'] as int?;
          if (productId == null) continue;
          final qty = row['quantity'] as int;

          final updated = await txn.rawUpdate(
            '''
            UPDATE products
            SET stock_available = stock_available - ?,
                stock_reserved = stock_reserved + ?
            WHERE id = ? AND stock_available >= ?
            ''',
            [qty, qty, productId, qty],
          );

          if (updated == 0) {
            throw StateError('Insufficient stock for product #$productId');
          }
          await txn.insert('stock_movements', {
            'product_id': productId,
            'product_name': (row['custom_name'] as String?) ?? 'طلبية #$orderId',
            'change_qty': -qty,
            'reason': 'شحن طلبية #$orderId',
            'notes': '',
            'created_at': DateTime.now().toIso8601String(),
          });
        }
      }

      if (newStatus == OrderStatus.delivered) {
        for (final row in itemRows) {
          final productId = row['product_id'] as int?;
          if (productId == null) continue;
          final qty = row['quantity'] as int;

          if (currentStatus == OrderStatus.shipped) {
            await txn.rawUpdate(
              '''
              UPDATE products
              SET stock_reserved = MAX(0, stock_reserved - ?)
              WHERE id = ?
              ''',
              [qty, productId],
            );
          } else {
            final updated = await txn.rawUpdate(
              '''
              UPDATE products
              SET stock_available = stock_available - ?
              WHERE id = ? AND stock_available >= ?
              ''',
              [qty, productId, qty],
            );
            if (updated == 0) {
              throw StateError('Insufficient stock for product #$productId');
            }
          }
        }
      }

      if (newStatus == OrderStatus.retour &&
          currentStatus == OrderStatus.shipped) {
        for (final row in itemRows) {
          final productId = row['product_id'] as int?;
          if (productId == null) continue;
          final qty = row['quantity'] as int;

          await txn.rawUpdate(
            '''
            UPDATE products
            SET stock_reserved = MAX(0, stock_reserved - ?),
                stock_available = stock_available + ?
            WHERE id = ?
            ''',
            [qty, qty, productId],
          );
          await txn.insert('stock_movements', {
            'product_id': productId,
            'product_name': (row['custom_name'] as String?) ?? 'طلبية #$orderId',
            'change_qty': qty,
            'reason': 'روتور طلبية #$orderId',
            'notes': '',
            'created_at': DateTime.now().toIso8601String(),
          });
        }
      }

      await txn.update(
        'orders',
        {
          'status': newStatus.dbValue,
          if (newStatus == OrderStatus.retour && retourCost != null)
            'retour_cost': retourCost,
          if (trackingCode != null && trackingCode.trim().isNotEmpty)
            'tracking_code': trackingCode.trim(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [orderId],
      );
    });
  }

  Future<List<SalesOrder>> getOrders({OrderStatus? status}) async {
    final db = await database;
    final rows = await db.query(
      'orders',
      where: status != null ? 'status = ?' : null,
      whereArgs: status != null ? [status.dbValue] : null,
      orderBy: 'created_at DESC',
    );

    final orders = <SalesOrder>[];
    for (final row in rows) {
      final orderId = row['id'] as int;
      final itemRows = await db.rawQuery(
        '''
        SELECT oi.*, p.name AS product_name
        FROM order_items oi
        LEFT JOIN products p ON p.id = oi.product_id
        WHERE oi.order_id = ?
        ''',
        [orderId],
      );
      orders.add(
        SalesOrder.fromMap(
          row,
          items: itemRows.map(OrderItem.fromMap).toList(),
        ),
      );
    }
    return orders;
  }

  // ==================== EXPENSES & ANALYTICS ====================

  Future<int> insertExpense(Expense expense) async {
    final db = await database;
    return db.insert('expenses', expense.toMap());
  }

  Future<ProfitSummary> getNetProfitSummary({
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await database;

    final whereParts = <String>[];
    final args = <Object>[];

    if (from != null) {
      whereParts.add('o.created_at >= ?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      whereParts.add('o.created_at <= ?');
      args.add(to.toIso8601String());
    }
    final dateFilter = whereParts.isEmpty ? '' : 'AND ${whereParts.join(' AND ')}';

    final deliveredSalesRow = await db.rawQuery(
      '''
      SELECT
        COUNT(*) AS cnt,
        COALESCE(SUM(o.total_amount), 0) AS total_sales
      FROM orders o
      WHERE o.status = 'delivered' $dateFilter
      ''',
      args,
    );

    final deliveredCostRow = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(oi.quantity * oi.unit_buy_price), 0) AS goods_cost
      FROM order_items oi
      INNER JOIN orders o ON o.id = oi.order_id
      WHERE o.status = 'delivered' $dateFilter
      ''',
      args,
    );

    final retourRow = await db.rawQuery(
      '''
      SELECT
        COUNT(*) AS cnt,
        COALESCE(SUM(o.retour_cost), 0) AS total_retour
      FROM orders o
      WHERE o.status = 'retour' $dateFilter
      ''',
      args,
    );

    final expWhere = <String>[];
    final expArgs = <Object>[];
    if (from != null) {
      expWhere.add('date >= ?');
      expArgs.add(from.toIso8601String());
    }
    if (to != null) {
      expWhere.add('date <= ?');
      expArgs.add(to.toIso8601String());
    }
    final expRow = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) AS total_exp
      FROM expenses
      ${expWhere.isEmpty ? '' : 'WHERE ${expWhere.join(' AND ')}'}
      ''',
      expArgs,
    );

    final codRows = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN o.delivery_type = 'local' OR o.is_cod_collected = 1 THEN o.total_amount ELSE 0 END), 0) AS collected_cash,
        COALESCE(SUM(CASE WHEN o.delivery_type != 'local' AND o.is_cod_collected = 0 THEN o.total_amount ELSE 0 END), 0) AS pending_cod
      FROM orders o
      WHERE o.status = 'delivered' $dateFilter
      ''',
      args,
    );

    return ProfitSummary(
      deliveredSales: (deliveredSalesRow.first['total_sales'] as num).toDouble(),
      deliveredGoodsCost: (deliveredCostRow.first['goods_cost'] as num).toDouble(),
      totalRetourCost: (retourRow.first['total_retour'] as num).toDouble(),
      totalExpenses: (expRow.first['total_exp'] as num).toDouble(),
      deliveredCount: deliveredSalesRow.first['cnt'] as int,
      retourCount: retourRow.first['cnt'] as int,
      collectedCash: (codRows.first['collected_cash'] as num?)?.toDouble() ?? 0,
      pendingCodCash: (codRows.first['pending_cod'] as num?)?.toDouble() ?? 0,
    );
  }

  Future<List<WilayaStat>> getWilayaStats({DateTime? from, DateTime? to}) async {
    final db = await database;
    final whereParts = <String>[];
    final args = <Object>[];

    if (from != null) {
      whereParts.add('created_at >= ?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      whereParts.add('created_at <= ?');
      args.add(to.toIso8601String());
    }

    final whereClause =
        whereParts.isEmpty ? '' : 'WHERE ${whereParts.join(' AND ')}';

    final rows = await db.rawQuery(
      '''
      SELECT
        wilaya,
        COUNT(*) AS total_orders,
        SUM(CASE WHEN status = 'delivered' THEN 1 ELSE 0 END) AS delivered_cnt,
        SUM(CASE WHEN status = 'retour' THEN 1 ELSE 0 END) AS retour_cnt
      FROM orders
      $whereClause
      GROUP BY wilaya
      ORDER BY total_orders DESC
      ''',
      args,
    );

    return rows
        .map(
          (r) => WilayaStat(
            wilaya: (r['wilaya'] as String?) ?? '',
            totalOrders: (r['total_orders'] as int?) ?? 0,
            deliveredCount: (r['delivered_cnt'] as int?) ?? 0,
            retourCount: (r['retour_cnt'] as int?) ?? 0,
          ),
        )
        .toList();
  }

  Future<List<ProductPerformanceStat>> getProductPerformanceStats({
    DateTime? from,
  }) async {
    final db = await database;
    final args = <Object>[];
    final dateFilter = from != null ? 'AND o.created_at >= ?' : '';
    if (from != null) args.add(from.toIso8601String());

    final rows = await db.rawQuery(
      '''
      SELECT
        COALESCE(p.name, oi.custom_name, 'منتج') AS prod_name,
        SUM(CASE WHEN o.status = 'delivered' THEN oi.quantity ELSE 0 END) AS sold_qty,
        SUM(CASE WHEN o.status = 'retour' THEN oi.quantity ELSE 0 END) AS retour_qty,
        COALESCE(SUM(CASE WHEN o.status = 'delivered' THEN oi.quantity * oi.unit_sell_price ELSE 0 END), 0) AS revenue,
        COALESCE(SUM(CASE WHEN o.status = 'delivered' THEN oi.quantity * (oi.unit_sell_price - oi.unit_buy_price) ELSE 0 END), 0) AS profit
      FROM order_items oi
      INNER JOIN orders o ON o.id = oi.order_id
      LEFT JOIN products p ON p.id = oi.product_id
      WHERE o.status IN ('delivered', 'retour') $dateFilter
      GROUP BY prod_name
      ORDER BY profit DESC
      ''',
      args,
    );

    return rows
        .map(
          (r) => ProductPerformanceStat(
            productName: (r['prod_name'] as String?) ?? 'منتج',
            soldQty: (r['sold_qty'] as int?) ?? 0,
            retourQty: (r['retour_qty'] as int?) ?? 0,
            revenue: (r['revenue'] as num?)?.toDouble() ?? 0,
            profit: (r['profit'] as num?)?.toDouble() ?? 0,
          ),
        )
        .toList();
  }

  // ==================== WILAYA RATES ====================

  Future<List<WilayaRate>> getWilayaRates() async {
    final db = await database;
    final rows = await db.query('wilaya_rates', orderBy: 'code ASC');
    return rows
        .map(
          (r) => WilayaRate(
            code: r['code'] as int,
            name: r['name'] as String,
            homeFee: (r['home_fee'] as num).toDouble(),
            deskFee: (r['desk_fee'] as num).toDouble(),
          ),
        )
        .toList();
  }

  Future<void> updateWilayaRate(int code, double homeFee, double deskFee) async {
    final db = await database;
    await db.update(
      'wilaya_rates',
      {'home_fee': homeFee, 'desk_fee': deskFee},
      where: 'code = ?',
      whereArgs: [code],
    );
  }

  // ==================== DEBTS / CREDIT ====================

  Future<List<DebtRecord>> getDebts() async {
    final db = await database;
    final rows = await db.query('debts', orderBy: 'created_at DESC');
    return rows.map(DebtRecord.fromMap).toList();
  }

  Future<int> insertDebt(DebtRecord debt) async {
    final db = await database;
    return db.insert('debts', debt.toMap());
  }

  Future<void> addDebtPayment(int id, double payment) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE debts SET paid_amount = MIN(total_amount, paid_amount + ?) WHERE id = ?',
      [payment, id],
    );
  }

  // ==================== BUNDLES (PACKS) ====================

  Future<List<ProductBundle>> getBundles() async {
    final db = await database;
    final bRows = await db.query('bundles', orderBy: 'id DESC');
    final bundles = <ProductBundle>[];
    for (final b in bRows) {
      final bId = b['id'] as int;
      final iRows = await db.rawQuery(
        '''
        SELECT bi.product_id, bi.quantity, p.name AS prod_name, p.buy_price
        FROM bundle_items bi
        INNER JOIN products p ON p.id = bi.product_id
        WHERE bi.bundle_id = ?
        ''',
        [bId],
      );
      bundles.add(
        ProductBundle(
          id: bId,
          name: b['name'] as String,
          bundlePrice: (b['bundle_price'] as num).toDouble(),
          items: iRows
              .map(
                (r) => BundleItem(
                  productId: r['product_id'] as int,
                  productName: r['prod_name'] as String,
                  quantity: r['quantity'] as int,
                  unitBuyPrice: (r['buy_price'] as num).toDouble(),
                ),
              )
              .toList(),
        ),
      );
    }
    return bundles;
  }

  Future<int> createBundle(String name, double price, List<BundleItem> items) async {
    final db = await database;
    return db.transaction((txn) async {
      final id = await txn.insert('bundles', {
        'name': name,
        'bundle_price': price,
      });
      for (final item in items) {
        await txn.insert('bundle_items', {
          'bundle_id': id,
          'product_id': item.productId,
          'quantity': item.quantity,
        });
      }
      return id;
    });
  }

  // ==================== CASH CLOSURE ====================

  Future<double> getTodayDeliveredCash() async {
    final db = await database;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).toIso8601String();
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(total_amount), 0) AS total
      FROM orders
      WHERE status = 'delivered' AND updated_at >= ?
      ''',
      [start],
    );
    return (rows.first['total'] as num).toDouble();
  }

  Future<int> insertCashClosure(CashClosure closure) async {
    final db = await database;
    return db.insert('cash_closures', closure.toMap());
  }

  Future<List<CashClosure>> getCashClosures() async {
    final db = await database;
    final rows = await db.query('cash_closures', orderBy: 'date DESC');
    return rows.map(CashClosure.fromMap).toList();
  }

  // ==================== QUICK REPLIES & PIN ====================

  Future<List<Map<String, dynamic>>> getQuickReplies() async {
    final db = await database;
    return db.query('quick_replies', orderBy: 'id ASC');
  }

  Future<void> insertQuickReply(String title, String body) async {
    final db = await database;
    await db.insert('quick_replies', {'title': title, 'body': body});
  }


  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }


  Future<Map<String, String>> getStoreSettings() async {
    return {
      'store_name': (await getSetting('store_name')) ?? 'LA BELLA By El Pedri',
      'store_subtitle': (await getSetting('store_subtitle')) ?? 'HAIR & SKIN CARE',
      'store_phone': (await getSetting('store_phone')) ?? '0550315154',
      'store_facebook': (await getSetting('store_facebook')) ?? 'La bella',
      'store_address': (await getSetting('store_address')) ?? 'شارع دبي، العلمة',
      'pdf_footer_note': (await getSetting('pdf_footer_note')) ?? '',
      'store_logo_path': (await getSetting('store_logo_path')) ?? '',
    };
  }

  Future<void> saveStoreSettings({
    required String storeName,
    required String subtitle,
    required String phone,
    required String facebook,
    required String address,
    String pdfFooter = '',
    String? logoPath,
  }) async {
    await setSetting('store_name', storeName.isEmpty ? 'LA BELLA By El Pedri' : storeName);
    await setSetting('store_subtitle', subtitle);
    await setSetting('store_phone', phone);
    await setSetting('store_facebook', facebook);
    await setSetting('store_address', address);
    await setSetting('pdf_footer_note', pdfFooter);
    if (logoPath != null) {
      await setSetting('store_logo_path', logoPath);
    }
  }

  Future<String?> getPinCode() async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: ['profit_pin'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final val = (rows.first['value'] as String).trim();
    return val.isEmpty ? null : val;
  }

  Future<void> setPinCode(String? pin) async {
    final db = await database;
    if (pin == null || pin.trim().isEmpty) {
      await db.delete('app_settings', where: 'key = ?', whereArgs: ['profit_pin']);
    } else {
      await db.insert(
        'app_settings',
        {'key': 'profit_pin', 'value': pin.trim()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  // ==================== BACKUP & CSV EXPORT ====================

  Future<String> exportDatabaseAsJson() async {
    final db = await database;
    final payload = {
      'exported_at': DateTime.now().toIso8601String(),
      'products': await db.query('products'),
      'orders': await db.query('orders'),
      'order_items': await db.query('order_items'),
      'expenses': await db.query('expenses'),
      'debts': await db.query('debts'),
      'cash_closures': await db.query('cash_closures'),
      'stock_movements': await db.query('stock_movements'),
      'blacklisted_phones': await db.query('blacklisted_phones'),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<void> importDatabaseFromJson(String jsonString) async {
    final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete('order_items');
      await txn.delete('orders');
      await txn.delete('products');
      await txn.delete('expenses');
      await txn.delete('debts');
      await txn.delete('cash_closures');
      await txn.delete('stock_movements');
      await txn.delete('blacklisted_phones');

      for (final row in (decoded['products'] as List? ?? [])) {
        await txn.insert('products', Map<String, dynamic>.from(row as Map));
      }
      for (final row in (decoded['orders'] as List? ?? [])) {
        await txn.insert('orders', Map<String, dynamic>.from(row as Map));
      }
      for (final row in (decoded['order_items'] as List? ?? [])) {
        await txn.insert('order_items', Map<String, dynamic>.from(row as Map));
      }
      for (final row in (decoded['expenses'] as List? ?? [])) {
        await txn.insert('expenses', Map<String, dynamic>.from(row as Map));
      }
      for (final row in (decoded['debts'] as List? ?? [])) {
        await txn.insert('debts', Map<String, dynamic>.from(row as Map));
      }
      for (final row in (decoded['cash_closures'] as List? ?? [])) {
        await txn.insert('cash_closures', Map<String, dynamic>.from(row as Map));
      }
      for (final row in (decoded['stock_movements'] as List? ?? [])) {
        await txn.insert('stock_movements', Map<String, dynamic>.from(row as Map));
      }
      for (final row in (decoded['blacklisted_phones'] as List? ?? [])) {
        await txn.insert('blacklisted_phones', Map<String, dynamic>.from(row as Map));
      }
    });
  }

  Future<String> exportOrdersCsv() async {
    final orders = await getOrders();
    final buffer = StringBuffer();
    buffer.writeln('ID,Date,Customer,Phone,Wilaya,DeliveryType,Courier,TrackingCode,Status,DeliveryFee,RetourCost,TotalAmount');
    for (final o in orders) {
      final safeName = '"${o.customerName.replaceAll('"', '""')}"';
      final safeWilaya = '"${o.wilaya.replaceAll('"', '""')}"';
      final safeCourier = '"${o.courierName.replaceAll('"', '""')}"';
      buffer.writeln(
        '${o.id ?? ''},${o.createdAt.toIso8601String()},$safeName,${o.phone},$safeWilaya,${o.deliveryType.name},$safeCourier,${o.trackingCode},${o.status.labelAr},${o.deliveryFee},${o.retourCost},${o.totalAmount}',
      );
    }
    return buffer.toString();
  }

extension on OrderItem {
  OrderItem copyWithOrderId(int newOrderId) {
    return OrderItem(
      id: id,
      orderId: newOrderId,
      productId: productId,
      productName: productName,
      quantity: quantity,
      unitBuyPrice: unitBuyPrice,
      unitSellPrice: unitSellPrice,
    );
  }

  Future<void> adjustProductStock({
    required int productId,
    required int changeQty,
    required String reason,
    String notes = '',
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('products', where: 'id = ?', whereArgs: [productId], limit: 1);
      if (rows.isEmpty) throw StateError('Product #$productId not found');
      final pName = rows.first['name'] as String;
      await txn.rawUpdate(
        'UPDATE products SET stock_available = MAX(0, stock_available + ?) WHERE id = ?',
        [changeQty, productId],
      );
      await txn.insert('stock_movements', {
        'product_id': productId,
        'product_name': pName,
        'change_qty': changeQty,
        'reason': reason,
        'notes': notes,
        'created_at': DateTime.now().toIso8601String(),
      });
    });
  }

  Future<List<StockMovement>> getStockMovements({int? productId, int limit = 120}) async {
    final db = await database;
    final rows = await db.query(
      'stock_movements',
      where: productId != null ? 'product_id = ?' : null,
      whereArgs: productId != null ? [productId] : null,
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(StockMovement.fromMap).toList();
  }

  Future<void> toggleCodCollected(int orderId, bool collected) async {
    final db = await database;
    await db.update(
      'orders',
      {
        'is_cod_collected': collected ? 1 : 0,
        'cod_collected_at': collected ? DateTime.now().toIso8601String() : null,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [orderId],
    );
  }

  Future<int> bulkUpdateOrderStatus({
    required List<int> orderIds,
    required OrderStatus newStatus,
  }) async {
    int updatedCount = 0;
    for (final id in orderIds) {
      try {
        await updateOrderStatus(orderId: id, newStatus: newStatus);
        updatedCount++;
      } catch (_) {}
    }
    return updatedCount;
  }

  Future<void> partialReturnOrder({
    required int orderId,
    required Map<int, int> returnedItemQtys,
    double extraRetourCost = 0,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final orderRows = await txn.query('orders', where: 'id = ?', whereArgs: [orderId], limit: 1);
      if (orderRows.isEmpty) throw StateError('Order #$orderId not found');
      final orderMap = orderRows.first;
      final itemRows = await txn.query('order_items', where: 'order_id = ?', whereArgs: [orderId]);

      double deductedValue = 0;
      for (final row in itemRows) {
        final itemId = row['id'] as int;
        final returnQty = returnedItemQtys[itemId] ?? 0;
        if (returnQty <= 0) continue;

        final origQty = row['quantity'] as int;
        final validReturn = returnQty > origQty ? origQty : returnQty;
        final unitSell = (row['unit_sell_price'] as num).toDouble();
        deductedValue += validReturn * unitSell;

        final newQty = origQty - validReturn;
        if (newQty <= 0) {
          await txn.delete('order_items', where: 'id = ?', whereArgs: [itemId]);
        } else {
          await txn.update('order_items', {'quantity': newQty}, where: 'id = ?', whereArgs: [itemId]);
        }

        final productId = row['product_id'] as int?;
        if (productId != null) {
          await txn.rawUpdate(
            'UPDATE products SET stock_available = stock_available + ? WHERE id = ?',
            [validReturn, productId],
          );
          final pRows = await txn.query('products', columns: ['name'], where: 'id = ?', whereArgs: [productId], limit: 1);
          final pName = pRows.isNotEmpty ? (pRows.first['name'] as String) : 'منتج';
          await txn.insert('stock_movements', {
            'product_id': productId,
            'product_name': pName,
            'change_qty': validReturn,
            'reason': 'رجوع جزئي (#$orderId)',
            'notes': 'إرجاع قطعة من طلبية',
            'created_at': DateTime.now().toIso8601String(),
          });
        }
      }

      final currentTotal = (orderMap['total_amount'] as num).toDouble();
      final currentRetour = (orderMap['retour_cost'] as num?)?.toDouble() ?? 0;
      final newTotal = (currentTotal - deductedValue).clamp(0, double.infinity).toDouble();

      await txn.update(
        'orders',
        {
          'total_amount': newTotal,
          'retour_cost': currentRetour + extraRetourCost,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [orderId],
      );
    });
  }

  Future<List<CustomerSummary>> getCustomerSummaries() async {
    final db = await database;
    final rows = await db.query('orders', orderBy: 'created_at DESC');
    final blRows = await db.query('blacklisted_phones');
    final blacklisted = blRows.map((e) => (e['phone'] as String).trim()).toSet();

    final Map<String, Map<String, dynamic>> grouped = {};
    for (final r in rows) {
      final phone = (r['phone'] as String).trim();
      if (phone.isEmpty) continue;
      final g = grouped.putIfAbsent(phone, () => {
        'name': r['customer_name'] as String,
        'phone': phone,
        'wilaya': r['wilaya'] as String,
        'total': 0,
        'delivered': 0,
        'retour': 0,
        'spent': 0.0,
      });
      g['total'] = (g['total'] as int) + 1;
      final st = r['status'] as String;
      if (st == OrderStatus.delivered.dbValue) {
        g['delivered'] = (g['delivered'] as int) + 1;
        g['spent'] = (g['spent'] as double) + (r['total_amount'] as num).toDouble();
      } else if (st == OrderStatus.retour.dbValue) {
        g['retour'] = (g['retour'] as int) + 1;
      }
    }

    final list = grouped.values.map((g) {
      final phone = g['phone'] as String;
      return CustomerSummary(
        customerName: g['name'] as String,
        phone: phone,
        wilaya: g['wilaya'] as String,
        totalOrders: g['total'] as int,
        deliveredCount: g['delivered'] as int,
        retourCount: g['retour'] as int,
        totalSpent: g['spent'] as double,
        isBlacklisted: blacklisted.contains(phone),
      );
    }).toList();

    list.sort((a, b) => b.totalSpent.compareTo(a.totalSpent));
    return list;
  }

  Future<bool> isPhoneBlacklisted(String phone) async {
    final clean = phone.trim();
    if (clean.isEmpty) return false;
    final db = await database;
    final rows = await db.query('blacklisted_phones', where: 'phone = ?', whereArgs: [clean], limit: 1);
    return rows.isNotEmpty;
  }

  Future<void> toggleBlacklistPhone(String phone, {String reason = ''}) async {
    final clean = phone.trim();
    if (clean.isEmpty) return;
    final db = await database;
    final existing = await db.query('blacklisted_phones', where: 'phone = ?', whereArgs: [clean], limit: 1);
    if (existing.isNotEmpty) {
      await db.delete('blacklisted_phones', where: 'phone = ?', whereArgs: [clean]);
    } else {
      await db.insert('blacklisted_phones', {
        'phone': clean,
        'reason': reason,
        'created_at': DateTime.now().toIso8601String(),
      });
    }
  }

  Future<String?> getStaffPinCode() async {
    final pin = await getSetting('app_staff_pin');
    if (pin == null || pin.trim().isEmpty) return null;
    return pin.trim();
  }

  Future<void> setStaffPinCode(String? pin) async {
    await setSetting('app_staff_pin', pin?.trim() ?? '');
  }


  Future<Map<String, Map<String, double>>> getCustomCourierRates() async {
    final raw = await getSetting('custom_courier_rates');
    if (raw == null || raw.trim().isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) {
        final m = Map<String, dynamic>.from(v as Map);
        return MapEntry(k, {
          'home': (m['home'] as num).toDouble(),
          'desk': (m['desk'] as num).toDouble(),
        });
      });
    } catch (_) {
      return {};
    }
  }

  Future<void> saveCustomCourierRate(
    int wilayaCode,
    String courierName,
    double homeFee,
    double deskFee,
  ) async {
    final current = await getCustomCourierRates();
    current['$wilayaCode|$courierName'] = {
      'home': homeFee,
      'desk': deskFee,
    };
    await setSetting('custom_courier_rates', jsonEncode(current));
  }


  Future<bool> hasActiveOrderForPhone(String phone) async {
    final clean = phone.trim();
    if (clean.length < 6) return false;
    final db = await database;
    final rows = await db.query(
      'orders',
      columns: ['id'],
      where: "phone = ? AND status IN ('pending', 'confirmed')",
      whereArgs: [clean],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<Map<String, dynamic>> getTodayQuickSummary() async {
    final db = await database;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day).toIso8601String();
    final todayRows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt, COALESCE(SUM(total_amount), 0) AS sales
      FROM orders
      WHERE created_at >= ? AND status != 'retour'
      ''',
      [todayStart],
    );
    final pendingCount = await getPendingOrdersCount();
    return {
      'todayOrders': (todayRows.first['cnt'] as int?) ?? 0,
      'todaySales': (todayRows.first['sales'] as num?)?.toDouble() ?? 0.0,
      'pendingOrders': pendingCount,
    };
  }

  Future<InventoryValuation> getInventoryValuation() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(stock_available * buy_price), 0) AS cost_val,
        COALESCE(SUM(stock_available * sell_price), 0) AS retail_val,
        COALESCE(SUM(stock_available), 0) AS units
      FROM products
    ''');
    final r = rows.first;
    return InventoryValuation(
      totalCostValue: (r['cost_val'] as num?)?.toDouble() ?? 0,
      totalRetailValue: (r['retail_val'] as num?)?.toDouble() ?? 0,
      totalUnits: (r['units'] as int?) ?? 0,
    );
  }

  Future<int> recordPurchaseInvoice({
    required String supplierName,
    required List<Map<String, dynamic>> items,
    bool isCredit = false,
    String notes = '',
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    double total = 0;
    for (final it in items) {
      total += (it['qty'] as int) * (it['buyPrice'] as double);
    }

    return db.transaction((txn) async {
      final invId = await txn.insert('purchase_invoices', {
        'supplier_name': supplierName,
        'total_amount': total,
        'is_credit': isCredit ? 1 : 0,
        'notes': notes,
        'created_at': now,
      });

      for (final it in items) {
        final pid = it['productId'] as int;
        final pName = it['productName'] as String;
        final qty = it['qty'] as int;
        final buyPrice = it['buyPrice'] as double;
        await txn.rawUpdate(
          'UPDATE products SET stock_available = stock_available + ?, buy_price = ?, supplier_name = ? WHERE id = ?',
          [qty, buyPrice, supplierName, pid],
        );
        await txn.insert('stock_movements', {
          'product_id': pid,
          'product_name': pName,
          'change_qty': qty,
          'reason': 'فاتورة شراء #$invId ($supplierName)',
          'notes': notes,
          'created_at': now,
        });
      }

      if (isCredit && total > 0) {
        await txn.insert('debts', {
          'person_name': supplierName,
          'phone': '',
          'type': 'supplier',
          'total_amount': total,
          'paid_amount': 0,
          'notes': 'فاتورة شراء #$invId',
          'created_at': now,
        });
      }

      return invId;
    });
  }

  Future<List<Map<String, dynamic>>> getPurchaseInvoices() async {
    final db = await database;
    return db.query('purchase_invoices', orderBy: 'created_at DESC', limit: 50);
  }

  Future<List<FollowUpCustomer>> getFollowUpCustomers({
    int minDays = 25,
    int maxDays = 90,
  }) async {
    final db = await database;
    final rows = await db.query(
      'orders',
      where: "status = 'delivered' AND phone != '-' AND phone != ''",
      orderBy: 'updated_at DESC',
    );
    final now = DateTime.now();
    final Map<String, Map<String, dynamic>> latestByPhone = {};
    for (final r in rows) {
      final phone = (r['phone'] as String).trim();
      latestByPhone.putIfAbsent(phone, () => r);
    }

    final result = <FollowUpCustomer>[];
    for (final r in latestByPhone.values) {
      final dt = DateTime.tryParse(r['updated_at'] as String) ?? now;
      final days = now.difference(dt).inDays;
      if (days >= minDays && days <= maxDays) {
        final oid = r['id'] as int;
        final itemRows = await db.rawQuery(
          '''
          SELECT COALESCE(p.name, oi.custom_name, 'منتج') AS pname, oi.quantity
          FROM order_items oi
          LEFT JOIN products p ON p.id = oi.product_id
          WHERE oi.order_id = ?
          ''',
          [oid],
        );
        final summary = itemRows.map((e) => '${e['pname']} ×${e['quantity']}').join('، ');
        result.add(FollowUpCustomer(
          customerName: r['customer_name'] as String,
          phone: (r['phone'] as String).trim(),
          wilaya: r['wilaya'] as String,
          lastDeliveredAt: dt,
          lastItemsSummary: summary,
          daysSinceDelivery: days,
        ));
      }
    }
    return result;
  }

  Future<String> exportProductsCsv() async {
    final prods = await getAllProducts();
    final buf = StringBuffer();
    buf.writeln('ID,Barcode,Name,Category,Variant,Supplier,BuyPrice,SellPrice,WholesalePrice,WholesaleMinQty,StockAvailable');
    for (final p in prods) {
      final cleanName = p.name.replaceAll(',', ' ');
      final cleanCat = p.category.replaceAll(',', ' ');
      buf.writeln('${p.id ?? ''},${p.barcode ?? ''},$cleanName,$cleanCat,${p.variant},${p.supplierName},${p.buyPrice},${p.sellPrice},${p.wholesalePrice},${p.wholesaleMinQty},${p.stockAvailable}');
    }
    return buf.toString();
  }

}
