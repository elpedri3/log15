import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'barcode_scanner_screen.dart';
import 'courier_comparator_screen.dart';
import 'visual_matcher.dart';
import 'fb_sales_database.dart';
import 'app_locale.dart';
import 'fb_sales_models.dart';
import 'wilayas_data.dart';

class QuickOrderScreen extends StatefulWidget {
  final SalesOrder? existingOrder;
  const QuickOrderScreen({super.key, this.existingOrder});

  @override
  State<QuickOrderScreen> createState() => _QuickOrderScreenState();
}

class _QuickOrderScreenState extends State<QuickOrderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _wilayaController = TextEditingController();
  final _courierController = TextEditingController();
  final _deliveryFeeController = TextEditingController(text: '0');
  final _discountController = TextEditingController(text: '0');
  bool _freeDelivery = false;
  bool _isWholesaleMode = false;
  bool _isBlacklisted = false;
  bool _hasActiveDuplicate = false;
  String _selectedCategory = 'الكل';
  String _paymentMethod = 'cash';
  final _productSearchController = TextEditingController();

  DeliveryType _deliveryType = DeliveryType.courier;
  bool _isHomeDelivery = true;
  bool _hideProfit = false;
  double _freeDeliveryMin = 0;
  String _productSearch = '';
  List<Product> _products = [];
  List<ProductBundle> _bundles = [];
  List<WilayaRate> _wilayaRates = [];
  WilayaRate? _selectedWilaya;
  CustomerHistory? _customerHistory;

  final Map<int, int> _cartQuantities = {};
  final List<OrderItem> _customItems = [];
  bool _isLoading = true;
  bool _isSaving = false;

  static const List<int> _popularWilayaCodes = [19, 16, 31, 25, 9];

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _wilayaController.dispose();
    _courierController.dispose();
    _deliveryFeeController.dispose();
    _discountController.dispose();
    _productSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    final items = await FbSalesDatabase.instance.getAllProducts();
    final bundles = await FbSalesDatabase.instance.getBundles();
    final rates = await FbSalesDatabase.instance.getWilayaRates();
    final pin = await FbSalesDatabase.instance.getPinCode();
    final defCourier = await FbSalesDatabase.instance.getSetting('default_courier');
    final freeMinStr = await FbSalesDatabase.instance.getSetting('free_delivery_min');
    final lastCourier = await FbSalesDatabase.instance.getSetting('last_courier');
    final lastType = await FbSalesDatabase.instance.getSetting('last_delivery_type');
    final freeMinVal = double.tryParse(freeMinStr ?? '0') ?? 0;

    if (widget.existingOrder == null) {
      if (lastCourier != null && lastCourier.isNotEmpty) {
        _courierController.text = lastCourier;
      }
      if (lastType == DeliveryType.local.dbValue) {
        _deliveryType = DeliveryType.local;
      }
    }
    if (widget.existingOrder != null) {
      final o = widget.existingOrder!;
      _nameController.text = o.customerName;
      _phoneController.text = o.phone;
      _wilayaController.text = o.wilaya;
      _deliveryType = o.deliveryType;
      _courierController.text = o.courierName;
      _deliveryFeeController.text = o.deliveryFee.toStringAsFixed(0);
        _discountController.text = o.discountAmount.toStringAsFixed(0);
        _freeDelivery = o.freeDelivery;
      for (final item in o.items) {
        if (item.productId != null) {
          _cartQuantities[item.productId!] = item.quantity;
        } else {
          _customItems.add(item);
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _products = items;
      _bundles = bundles;
      if (widget.existingOrder != null) {
        _paymentMethod = widget.existingOrder!.paymentMethod;
      }
      _wilayaRates = rates;
      _hideProfit = pin != null;
      _freeDeliveryMin = freeMinVal;
      if (widget.existingOrder == null && defCourier != null && defCourier.isNotEmpty) {
        _courierController.text = defCourier;
      }
      _isLoading = false;
    });
  }

  Future<void> _checkCustomerHistory(String phone) async {
    final hist = await FbSalesDatabase.instance.getCustomerHistoryByPhone(phone);
    final blocked = await FbSalesDatabase.instance.isPhoneBlacklisted(phone);
    final dup = widget.existingOrder == null
        ? await FbSalesDatabase.instance.hasActiveOrderForPhone(phone)
        : false;
    if (!mounted) return;
    setState(() {
      _customerHistory = hist;
      _isBlacklisted = blocked;
      _hasActiveDuplicate = dup;
    });
  }

  void _applyWilayaFee(WilayaRate? rate) {
    if (rate == null) return;
    _selectedWilaya = rate;
    _wilayaController.text = rate.displayName;
    if (_deliveryType == DeliveryType.courier) {
      final fee = _isHomeDelivery ? rate.homeFee : rate.deskFee;
      _deliveryFeeController.text = fee.toStringAsFixed(0);
    }
    HapticFeedback.selectionClick();
    setState(() {});
  }

  Future<void> _recognizeAndAddToOrder() async {
    final matched = await VisualProductMatcher.captureAndMatch(context, _products);
    if (matched != null && mounted) {
      _incrementProduct(matched, 1);
      _showMessage(AppLang.tr('تمت إضافة "${matched.displayName}" بالصورة.', '"${matched.displayName}" ajouté.'));
    }
  }

  Future<void> _scanAndAddToOrder() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const BarcodeScannerScreen(
          title: 'مسح منتج لإضافته للطلبية',
        ),
      ),
    );
    if (code == null || !mounted) return;

    final product = await FbSalesDatabase.instance.getProductByBarcode(code);
    if (!mounted) return;

    if (product != null) {
      await FbSalesDatabase.instance.setSetting('last_delivery_type', _deliveryType.dbValue);
      if (_deliveryType == DeliveryType.courier && _courierController.text.trim().isNotEmpty) {
        await FbSalesDatabase.instance.setSetting('last_courier', _courierController.text.trim());
      }
      HapticFeedback.mediumImpact();
      _incrementProduct(product, 1);
      _showMessage('تمت إضافة "${product.displayName}" إلى الطلبية.');
    } else {
      _showMessage('الباركود غير مسجل في المخزون، يمكنك إضافته كمنتج حر.');
      await _addCustomNoStockItemDialog(initialName: 'منتج ($code)');
    }
  }

  void _addBundleToOrder(ProductBundle bundle) {
    if (bundle.items.isEmpty) return;
    double regularTotal = 0;
    for (final bi in bundle.items) {
      final prod = _products.cast<Product?>().firstWhere((p) => p?.id == bi.productId, orElse: () => null);
      if (prod == null || (prod.stockAvailable - (_cartQuantities[prod.id] ?? 0)) < bi.quantity) {
        _showMessage('مخزون غير كافٍ لمكون الباقة: ${bi.productName}');
        return;
      }
      regularTotal += prod.sellPrice * bi.quantity;
    }
    HapticFeedback.selectionClick();
    setState(() {
      for (final bi in bundle.items) {
        _cartQuantities[bi.productId] = (_cartQuantities[bi.productId] ?? 0) + bi.quantity;
      }
      final bundleDiscount = (regularTotal - bundle.bundlePrice).clamp(0, double.infinity);
      if (bundleDiscount > 0) {
        final curDisc = double.tryParse(_discountController.text.trim()) ?? 0;
        _discountController.text = (curDisc + bundleDiscount).toStringAsFixed(0);
      }
    });
    _showMessage('تمت إضافة باقة "${bundle.name}" وخصم مكوناتها من المخزون.');
  }

  Future<void> _addCustomNoStockItemDialog({String initialName = ''}) async {
    final nameCtrl = TextEditingController(text: initialName);
    final qtyCtrl = TextEditingController(text: '1');
    final priceCtrl = TextEditingController();
    final dialogKey = GlobalKey<FormState>();

    final added = await showDialog<OrderItem>(
      context: context,
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إضافة منتج حر (بلا مخزون)'),
            content: Form(
              key: dialogKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'اسم المنتج'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'الكمية'),
                          validator: (v) =>
                              (int.tryParse(v?.trim() ?? '') ?? 0) <= 0
                                  ? 'غير صالح'
                                  : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: priceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'السعر (دج)'),
                          validator: (v) =>
                              double.tryParse(v?.trim() ?? '') == null
                                  ? 'غير صالح'
                                  : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  if (!dialogKey.currentState!.validate()) return;
                  Navigator.pop(
                    context,
                    OrderItem(
                      productId: null,
                      productName: nameCtrl.text.trim(),
                      quantity: int.parse(qtyCtrl.text.trim()),
                      unitBuyPrice: 0,
                      unitSellPrice: double.parse(priceCtrl.text.trim()),
                    ),
                  );
                },
                child: const Text('إضافة'),
              ),
            ],
          ),
        );
      },
    );

    if (added != null) {
      setState(() => _customItems.add(added));
    }
  }

  Future<void> _smartPasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (raw.isEmpty) {
      _showMessage('الحافظة فارغة، انسخ رسالة الزبون أولاً.');
      return;
    }

    final phoneMatch = RegExp(r'(0[567]\d{8})').firstMatch(
      raw.replaceAll(RegExp(r'[\s\-\.]'), ''),
    );
    if (phoneMatch != null) {
      _phoneController.text = phoneMatch.group(1)!;
      _checkCustomerHistory(_phoneController.text);
    }

    final lines = raw
        .split(RegExp(r'[\n،,]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    for (final line in lines) {
      final cleaned = line.replaceAll(RegExp(r'[\s\-\.]'), '');
      if (phoneMatch != null && cleaned.contains(phoneMatch.group(1)!)) {
        continue;
      }
      if (_nameController.text.trim().isEmpty) {
        _nameController.text = line;
      } else if (_wilayaController.text.trim().isEmpty) {
        _wilayaController.text = line;
        for (final w in _wilayaRates) {
          if (line.contains(w.name)) {
            _applyWilayaFee(w);
            break;
          }
        }
        break;
      }
    }

    setState(() {});
    _showMessage('تم استخراج المعلومات المتاحة من الرسالة.');
  }

  double get _discountAmount =>
      (double.tryParse(_discountController.text.trim()) ?? 0).clamp(0, double.infinity).toDouble();

  double get _productsSubtotal {
    double sum = 0;
    for (final p in _products) {
      final qty = _cartQuantities[p.id] ?? 0;
      if (qty > 0) {
        sum += qty * p.effectivePrice(isWholesale: _isWholesaleMode, qty: qty);
      }
    }
    for (final item in _customItems) {
      sum += item.lineTotal;
    }
    return sum;
  }

  double get _expectedProfit {
    double profit = 0;
    for (final p in _products) {
      final qty = _cartQuantities[p.id] ?? 0;
      if (qty > 0) {
        final unitSell = p.effectivePrice(isWholesale: _isWholesaleMode, qty: qty);
        profit += qty * (unitSell - p.buyPrice);
      }
    }
    for (final item in _customItems) {
      profit += item.lineTotal - item.lineCost;
    }
    return profit - _discountAmount;
  }

  bool get _isFreeDeliveryEffective =>
      _freeDelivery || (_freeDeliveryMin > 0 && _productsSubtotal >= _freeDeliveryMin);

  double get _deliveryFee {
    if (_isFreeDeliveryEffective) return 0;
    return double.tryParse(_deliveryFeeController.text.trim()) ?? 0;
  }

  double get _grandTotal =>
      (_productsSubtotal - _discountAmount + _deliveryFee).clamp(0, double.infinity).toDouble();

  void _incrementProduct(Product product, int step) {
    if (product.id == null) return;
    if (product.stockAvailable <= 0) {
      _showMessage('المنتج "${product.name}" نفد من المخزون.');
      return;
    }
    final current = _cartQuantities[product.id!] ?? 0;
    final next = (current + step).clamp(0, product.stockAvailable);
    if (next == current) {
      _showMessage('الكمية المتوفرة من ${product.name} هي ${product.stockAvailable} فقط.');
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _cartQuantities[product.id!] = next);
  }

  void _decrementProduct(Product product) {
    if (product.id == null) return;
    final current = _cartQuantities[product.id!] ?? 0;
    if (current <= 0) return;
    setState(() {
      if (current == 1) {
        _cartQuantities.remove(product.id!);
      } else {
        _cartQuantities[product.id!] = current - 1;
      }
    });
  }

  Future<void> _saveOrder() async {
    if (!_formKey.currentState!.validate()) return;
    if (_cartQuantities.isEmpty && _customItems.isEmpty) {
      _showMessage('اختر منتجاً واحداً على الأقل.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final now = DateTime.now();
      final items = <OrderItem>[..._customItems];
      for (final p in _products) {
        final qty = _cartQuantities[p.id] ?? 0;
        if (qty > 0) {
          items.add(
            OrderItem(
              productId: p.id!,
              productName: p.displayName,
              quantity: qty,
              unitBuyPrice: p.buyPrice,
              unitSellPrice: p.effectivePrice(isWholesale: _isWholesaleMode, qty: qty),
            ),
          );
        }
      }

      if (widget.existingOrder != null) {
        final updated = SalesOrder(
          id: widget.existingOrder!.id,
          customerName: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          wilaya: _wilayaController.text.trim(),
          deliveryType: _deliveryType,
          courierName: _deliveryType == DeliveryType.courier
              ? _courierController.text.trim()
              : 'محلي',
          trackingCode: widget.existingOrder!.trackingCode,
          deliveryFee: _deliveryFee,
          discountAmount: _discountAmount,
          freeDelivery: _isFreeDeliveryEffective,
          paymentMethod: _paymentMethod,
          retourCost: widget.existingOrder!.retourCost,
          status: widget.existingOrder!.status,
          totalAmount: _grandTotal,
          createdAt: widget.existingOrder!.createdAt,
          updatedAt: now,
          items: items,
        );
        await FbSalesDatabase.instance.updateOrder(updated);
      } else {
        final order = SalesOrder(
          customerName: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          wilaya: _wilayaController.text.trim(),
          deliveryType: _deliveryType,
          courierName: _deliveryType == DeliveryType.courier
              ? _courierController.text.trim()
              : 'محلي',
          deliveryFee: _deliveryFee,
          discountAmount: _discountAmount,
          freeDelivery: _isFreeDeliveryEffective,
          paymentMethod: _paymentMethod,
          status: OrderStatus.pending,
          totalAmount: _grandTotal,
          createdAt: now,
          updatedAt: now,
          items: items,
        );
        await FbSalesDatabase.instance.createOrder(order);
      }

      HapticFeedback.mediumImpact();
      if (!mounted) return;
      _showMessage(
        widget.existingOrder != null
            ? 'تم تعديل الطلبية بنجاح.'
            : 'تم تسجيل الطلبية بنجاح.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      _showMessage('حدث خطأ أثناء الحفظ: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final popularRates = _wilayaRates
        .where((w) => _popularWilayaCodes.contains(w.code))
        .toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.existingOrder != null ? 'تعديل الطلبية' : 'إضافة طلبية سريعة',
          ),
          actions: [
            IconButton(
              onPressed: _recognizeAndAddToOrder,
              icon: const Icon(Icons.camera_alt_outlined),
              tooltip: AppLang.tr('تعرف بالصورة', 'Reconnaître par photo'),
            ),
            IconButton(
              onPressed: _scanAndAddToOrder,
              icon: const Icon(Icons.qr_code_scanner),
              tooltip: AppLang.tr('مسح باركود منتج', 'Scanner'),
            ),
            TextButton.icon(
              onPressed: _smartPasteFromClipboard,
              icon: const Icon(Icons.content_paste_go, color: Colors.white),
              label: const Text('لصق ذكي', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _formKey,
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          _buildCustomerSection(popularRates),
                          if (_bundles.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            const Text(
                              'الباقات والعروض',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: _bundles
                                    .map(
                                      (b) => Padding(
                                        padding: const EdgeInsets.only(left: 8),
                                        child: ActionChip(
                                          avatar: const Icon(Icons.card_giftcard, size: 18),
                                          label: Text(
                                            '${b.name} (${b.bundlePrice.toStringAsFixed(0)} دج)',
                                          ),
                                          onPressed: () => _addBundleToOrder(b),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'المنتجات',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _addCustomNoStockItemDialog(),
                                icon: const Icon(Icons.add_circle_outline),
                                label: const Text('منتج حر (بلا مخزون)'),
                              ),
                            ],
                          ),
                          TextField(
                            controller: _productSearchController,
                            onChanged: (v) => setState(() => _productSearch = v),
                            decoration: InputDecoration(
                              hintText: 'بحث سريع عن منتج...',
                              prefixIcon: const Icon(Icons.search),
                              isDense: true,
                              suffixIcon: _productSearch.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: () {
                                        _productSearchController.clear();
                                        setState(() => _productSearch = '');
                                      },
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (_customItems.isNotEmpty) ...[
                            ..._customItems.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final item = entry.value;
                              return Card(
                                color: Colors.amber.shade50,
                                child: ListTile(
                                  title: Text(item.productName ?? ''),
                                  subtitle: Text(
                                    'الكمية: ${item.quantity} × ${item.unitSellPrice.toStringAsFixed(0)} دج',
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                                    onPressed: () {
                                      setState(() => _customItems.removeAt(idx));
                                    },
                                  ),
                                ),
                              );
                            }),
                            const SizedBox(height: 8),
                          ],
                          _buildProductGrid(),
                        ],
                      ),
                    ),
                    _buildBottomSummaryBar(),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildCustomerSection(List<WilayaRate> popularRates) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'اسم الزبون',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'أدخل اسم الزبون' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              onChanged: _checkCustomerHistory,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'أدخل الرقم' : null,
            ),
            if (_hasActiveDuplicate)
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amber.shade700),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.content_copy, color: Colors.orange, size: 18),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'تنبيه: توجد طلبية قيد التأكيد أو مؤكدة لهذا الرقم حالياً!',
                          style: TextStyle(color: Colors.deepOrange, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_isBlacklisted)
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.block, color: Colors.red, size: 18),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'تحذير: هذا الرقم مسجل في القائمة السوداء!',
                          style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_customerHistory != null && _customerHistory!.totalOrders > 0) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _customerHistory!.retourCount > 0
                      ? Colors.red.shade50
                      : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _customerHistory!.retourCount > 0
                        ? Colors.red.shade300
                        : Colors.green.shade300,
                  ),
                ),
                child: Text(
                  _customerHistory!.retourCount > 0
                      ? 'تنبيه: هذا الزبون لديه ${_customerHistory!.retourCount} روتور سابق (من أصل ${_customerHistory!.totalOrders} طلبيات)!'
                      : 'زبون وفي: لديه ${_customerHistory!.deliveredCount} طلبيات مسلّمة بنجاح.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: _customerHistory!.retourCount > 0
                        ? Colors.red.shade800
                        : Colors.green.shade800,
                  ),
                ),
              ),
            ],
            if (popularRates.isNotEmpty) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: popularRates
                      .map(
                        (w) => Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ActionChip(
                            label: Text(w.name),
                            onPressed: () => _applyWilayaFee(w),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
            const SizedBox(height: 8),
            if (_wilayaRates.isNotEmpty)
              DropdownButtonFormField<WilayaRate>(
                value: _selectedWilaya,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'اختر الولاية (58 ولاية)',
                  prefixIcon: Icon(Icons.map_outlined),
                ),
                items: _wilayaRates
                    .map(
                      (w) => DropdownMenuItem(
                        value: w,
                        child: Text(w.displayName),
                      ),
                    )
                    .toList(),
                onChanged: _applyWilayaFee,
              ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _wilayaController,
              decoration: const InputDecoration(
                labelText: 'الولاية / العنوان التفصيلي',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'أدخل الولاية' : null,
            ),
            const SizedBox(height: 12),
            SegmentedButton<DeliveryType>(
              segments: const [
                ButtonSegment(
                  value: DeliveryType.courier,
                  label: Text('شركة توصيل'),
                  icon: Icon(Icons.local_shipping_outlined),
                ),
                ButtonSegment(
                  value: DeliveryType.local,
                  label: Text('توصيل محلي'),
                  icon: Icon(Icons.storefront_outlined),
                ),
              ],
              selected: {_deliveryType},
              onSelectionChanged: (val) {
                setState(() {
                  _deliveryType = val.first;
                  if (_deliveryType == DeliveryType.local) {
                    _deliveryFeeController.text = '0';
                  } else if (_selectedWilaya != null) {
                    _applyWilayaFee(_selectedWilaya);
                  }
                });
              },
            ),
            if (_deliveryType == DeliveryType.courier) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('توصيل للمنزل'),
                    selected: _isHomeDelivery,
                    onSelected: (_) {
                      _isHomeDelivery = true;
                      _applyWilayaFee(_selectedWilaya);
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('توصيل للمكتب'),
                    selected: !_isHomeDelivery,
                    onSelected: (_) {
                      _isHomeDelivery = false;
                      _applyWilayaFee(_selectedWilaya);
                    },
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                if (_deliveryType == DeliveryType.courier) ...[
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: algerianCouriers.contains(_courierController.text.trim())
                          ? _courierController.text.trim()
                          : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: AppLang.tr('شركة التوصيل', 'Société de livraison'),
                      ),
                      items: algerianCouriers
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _courierController.text = val);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: TextFormField(
                    controller: _deliveryFeeController,
                    keyboardType: TextInputType.number,
                    enabled: !_freeDelivery,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'سعر التوصيل (دج)',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _discountController,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'تخفيض / خصم (دج)',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  selected: _freeDelivery,
                  label: Text(AppLang.tr('توصيل مجاني', 'Gratuit')),
                  onSelected: (v) => setState(() => _freeDelivery = v),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  selected: _isWholesaleMode,
                  label: Text(AppLang.tr('سعر الجملة', 'Gros')),
                  onSelected: (v) => setState(() => _isWholesaleMode = v),
                ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('دفع نقداً (Cash)', style: TextStyle(fontSize: 12)),
                  selected: _paymentMethod == 'cash',
                  onSelected: (_) => setState(() => _paymentMethod = 'cash'),
                ),
                ChoiceChip(
                  label: const Text('BaridiMob / CCP', style: TextStyle(fontSize: 12)),
                  selected: _paymentMethod == 'baridimob',
                  onSelected: (_) => setState(() => _paymentMethod = 'baridimob'),
                ),
                ChoiceChip(
                  label: const Text('كريدي (Crédit)', style: TextStyle(fontSize: 12)),
                  selected: _paymentMethod == 'credit',
                  onSelected: (_) => setState(() => _paymentMethod = 'credit'),
                ),
              ],
            ),
              ],
            ),
            if (_deliveryType == DeliveryType.courier) ...[
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final wMatch = algerianWilayas.firstWhere(
                    (w) => _wilayaController.text.contains(w.name) || _wilayaController.text == w.displayName,
                    orElse: () => algerianWilayas.firstWhere((w) => w.code == 16),
                  );
                  final cheapest = getCourierQuotesForWilaya(wMatch).first;
                  return InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CourierComparatorScreen(initialWilaya: _wilayaController.text),
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.teal.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(cheapest.company.icon, color: cheapest.company.color, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'أرخص توصيل لـ ${wMatch.name}: ${cheapest.company.name} (${cheapest.homeFee.toStringAsFixed(0)} دج منزل / ${cheapest.deskFee.toStringAsFixed(0)} دج مكتب)',
                              style: TextStyle(fontSize: 12, color: Colors.teal.shade900, fontWeight: FontWeight.w600),
                            ),
                          ),
                          const Icon(Icons.map_outlined, size: 18, color: Colors.teal),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProductGrid() {
    final filtered = _productSearch.trim().isEmpty
        ? _products
        : _products
            .where((p) =>
                p.displayName
                    .toLowerCase()
                    .contains(_productSearch.trim().toLowerCase()) ||
                p.category
                    .toLowerCase()
                    .contains(_productSearch.trim().toLowerCase()))
            .toList();

    if (filtered.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: Text('لا توجد منتجات مطابقة.')),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: filtered.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.96,
      ),
      itemBuilder: (context, index) {
        final product = filtered[index];
        final qty = _cartQuantities[product.id] ?? 0;
        final isSelected = qty > 0;
        final isOut = product.stockAvailable <= 0;

        return Opacity(
          opacity: isOut ? 0.5 : 1.0,
          child: InkWell(
            onTap: () => _incrementProduct(product, 1),
            borderRadius: BorderRadius.circular(12),
            child: Card(
              elevation: isSelected ? 3 : 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Colors.grey.shade300,
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (product.imagePath != null &&
                        File(product.imagePath!).existsSync())
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(product.imagePath!),
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      product.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    Text(
                      '${product.sellPrice.toStringAsFixed(0)} دج',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isOut ? 'نفد' : 'المتاح: ${product.stockAvailable}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isOut ? FontWeight.bold : FontWeight.normal,
                            color: (isOut || product.isLowStock)
                                ? Colors.red
                                : Colors.grey,
                          ),
                        ),
                        if (isSelected)
                          Row(
                            children: [
                              InkWell(
                                onTap: () => _decrementProduct(product),
                                child: const Icon(Icons.remove_circle_outline, size: 20),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Text(
                                  '$qty',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              InkWell(
                                onTap: () => _incrementProduct(product, 5),
                                child: const Text(
                                  '+5',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.indigo,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomSummaryBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black12)],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'المجموع الكلي: ${_grandTotal.toStringAsFixed(0)} دج',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    _hideProfit
                        ? 'السلع: ${_productsSubtotal.toStringAsFixed(0)} دج + التوصيل: ${_deliveryFee.toStringAsFixed(0)} دج'
                        : 'الربح المتوقع: ${_expectedProfit.toStringAsFixed(0)} دج',
                    style: TextStyle(
                      fontSize: 12,
                      color: _hideProfit ? Colors.grey : Colors.green.shade700,
                      fontWeight: _hideProfit ? FontWeight.normal : FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveOrder,
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(widget.existingOrder != null ? 'تحديث' : 'حفظ الطلبية'),
            ),
          ],
        ),
      ),
    );
  }
}
