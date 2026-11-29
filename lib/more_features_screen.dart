import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_locale.dart';
import 'barcode_scanner_screen.dart';
import 'barcode_labels_pdf.dart';
import 'bon_livraison_pdf.dart';
import 'purchase_invoice_screen.dart';
import 'catalog_pdf.dart';
import 'courier_comparator_screen.dart';
import 'customers_crm_screen.dart';
import 'settings_backup_screen.dart';
import 'fb_sales_database.dart';
import 'fb_sales_models.dart';
import 'general_settings_screen.dart';

class MoreFeaturesScreen extends StatefulWidget {
  const MoreFeaturesScreen({super.key});

  @override
  State<MoreFeaturesScreen> createState() => _MoreFeaturesScreenState();
}

class _MoreFeaturesScreenState extends State<MoreFeaturesScreen> {
  bool _isBusy = false;

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _copyJsonBackup() async {
    setState(() => _isBusy = true);
    try {
      final jsonStr = await FbSalesDatabase.instance.exportDatabaseAsJson();
      await Clipboard.setData(ClipboardData(text: jsonStr));
      if (!mounted) return;
      _showMsg('تم نسخ النسخة الاحتياطية (JSON) إلى الحافظة.');
    } catch (e) {
      if (!mounted) return;
      _showMsg('خطأ: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _copyCsvOrders() async {
    setState(() => _isBusy = true);
    try {
      final csvStr = await FbSalesDatabase.instance.exportOrdersCsv();
      await Clipboard.setData(ClipboardData(text: csvStr));
      if (!mounted) return;
      _showMsg('تم نسخ جدول الطلبيات (CSV) إلى الحافظة.');
    } catch (e) {
      if (!mounted) return;
      _showMsg('خطأ: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _restoreJsonBackupDialog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('استرجاع نسخة احتياطية (JSON)'),
          content: TextField(
            controller: ctrl,
            maxLines: 5,
            decoration: const InputDecoration(
              hintText: 'الصق محتوى JSON هنا...',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('استرجاع'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || ctrl.text.trim().isEmpty) return;
    setState(() => _isBusy = true);
    try {
      await FbSalesDatabase.instance.importDatabaseFromJson(ctrl.text.trim());
      if (!mounted) return;
      _showMsg('تم استرجاع البيانات بنجاح.');
    } catch (e) {
      if (!mounted) return;
      _showMsg('بيانات غير صالحة: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _configurePinDialog() async {
    final currentPin = await FbSalesDatabase.instance.getPinCode();
    if (!mounted) return;
    final ctrl = TextEditingController(text: currentPin ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(AppLang.tr('قفل الأرباح برمز سري (PIN)', 'Code PIN bénéfices')),
          content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'أدخل الرمز السري (اتركه فارغاً لإلغاء القفل)',
              hintText: 'مثلاً 1234',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () async {
                await FbSalesDatabase.instance.setPinCode(ctrl.text.trim());
                if (context.mounted) Navigator.pop(context, true);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      _showMsg(
        ctrl.text.trim().isEmpty
            ? 'تم إلغاء قفل الأرباح.'
            : 'تم تفعيل قفل الأرباح وأسعار الشراء.',
      );
    }
  }

  Future<void> _exportCatalogPdf() async {
    setState(() => _isBusy = true);
    try {
      final products = await FbSalesDatabase.instance.getAllProducts();
      await CatalogPdfService.printOrShareCatalog(products);
    } catch (e) {
      if (!mounted) return;
      _showMsg('تعذر توليد الكتالوج: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppLang.tr('المزيد والأدوات', 'Plus & Outils')),
          actions: [
            IconButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const GeneralSettingsScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.settings_outlined),
              tooltip: AppLang.tr('الإعدادات العامة', 'Paramètres'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFEAD2D8)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        'assets/logo.jpg',
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'LA BELLA By El Pedri',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 4),
                          Text('الهاتف: 0550315154'),
                          Text('شارع دبي، العلمة — صفحة La bella'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_isBusy) const LinearProgressIndicator(),
            const SizedBox(height: 12),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.35,
              children: [
                _toolCard(
                  icon: Icons.point_of_sale,
                  color: Colors.indigo,
                  title: 'كاشير المحل السريع',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DirectPosScreen()),
                  ),
                ),
                _toolCard(
                  icon: Icons.card_giftcard,
                  color: Colors.purple,
                  title: 'الباقات والعروض',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const BundlesScreen()),
                  ),
                ),
                _toolCard(
                  icon: Icons.account_balance_wallet_outlined,
                  color: Colors.orange,
                  title: 'الديون والكريدي',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DebtsScreen()),
                  ),
                ),
                _toolCard(
                  icon: Icons.calculate_outlined,
                  color: Colors.teal,
                  title: 'إغلاق الصندوق',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CashClosureScreen()),
                  ),
                ),
                _toolCard(
                  icon: Icons.message_outlined,
                  color: Colors.blue,
                  title: 'الردود السريعة',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const QuickRepliesScreen()),
                  ),
                ),
                _toolCard(
                  icon: Icons.menu_book_outlined,
                  color: Colors.pink,
                  title: 'كتالوج PDF',
                  onTap: _isBusy ? () {} : _exportCatalogPdf,
                ),
                _toolCard(
                  icon: Icons.local_shipping_outlined,
                  color: Colors.brown,
                  title: 'أسعار 58 ولاية',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const WilayaRatesScreen()),
                  ),
                ),
                _toolCard(
                  icon: Icons.map_rounded,
                  color: const Color(0xFFB8863B),
                  title: 'مقارن التوصيل 58 ولاية',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CourierComparatorScreen()),
                  ),
                ),
                _toolCard(
                  icon: Icons.people_alt_outlined,
                  color: Colors.deepPurple,
                  title: 'سجل الزبائن CRM',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CustomersCrmScreen()),
                  ),
                ),
                _toolCard(
                  icon: Icons.qr_code_2,
                  color: Colors.cyan.shade700,
                  title: 'ملصقات الباركود A4',
                  onTap: () async {
                    final prods = await FbSalesDatabase.instance.getAllProducts();
                    if (prods.isEmpty) {
                      _showMsg('لا توجد منتجات لطباعة ملصقاتها.');
                      return;
                    }
                    await BarcodeLabelsPdf.shareOrPrintStickers(products: prods);
                  },
                ),
                _toolCard(
                  icon: Icons.save_alt,
                  color: Colors.green.shade700,
                  title: 'حفظ النسخة كملف',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsBackupScreen()),
                  ),
                ),
                _toolCard(
                  icon: Icons.receipt_outlined,
                  color: Colors.deepOrange,
                  title: 'فواتير الشراء',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PurchaseInvoiceScreen()),
                  ),
                ),
                _toolCard(
                  icon: Icons.lock_outline,
                  color: const Color(0xFF5A1846),
                  title: 'قفل الأرباح PIN',
                  onTap: _configurePinDialog,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFEAD2D8)),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.backup_outlined),
                    title: const Text('نسخ احتياطي للبيانات (JSON)'),
                    onTap: _isBusy ? null : _copyJsonBackup,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.restore_outlined),
                    title: const Text('استرجاع نسخة احتياطية (JSON)'),
                    onTap: _isBusy ? null : _restoreJsonBackupDialog,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.table_chart_outlined),
                    title: const Text('تصدير الطلبيات (CSV)'),
                    onTap: _isBusy ? null : _copyCsvOrders,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolCard({
    required IconData icon,
    required Color color,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFEAD2D8)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==================== 1. DIRECT POS (CAISSE) ====================

class DirectPosScreen extends StatefulWidget {
  const DirectPosScreen({super.key});

  @override
  State<DirectPosScreen> createState() => _DirectPosScreenState();
}

class _DirectPosScreenState extends State<DirectPosScreen> {
  List<Product> _products = [];
  final Map<int, int> _cart = {};
  bool _loading = true;
  bool _isWholesale = false;
  String _paymentMethod = 'cash';
  String _selectedCat = 'الكل';
  final _discountCtrl = TextEditingController(text: '0');
  final _paidCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await FbSalesDatabase.instance.getAllProducts();
    if (!mounted) return;
    setState(() {
      _products = list;
      _loading = false;
    });
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (code == null || !mounted) return;
    final p = await FbSalesDatabase.instance.getProductByBarcode(code);
    if (!mounted) return;
    if (p == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الباركود غير موجود في المخزون')),
      );
      return;
    }
    HapticFeedback.mediumImpact();
    _add(p);
  }

  void _add(Product p) {
    if (p.id == null) return;
    final cur = _cart[p.id!] ?? 0;
    if (cur >= p.stockAvailable) return;
    HapticFeedback.selectionClick();
    setState(() => _cart[p.id!] = cur + 1);
  }

  double get _discount =>
      (double.tryParse(_discountCtrl.text.trim()) ?? 0).clamp(0, double.infinity).toDouble();

  double get _subtotal {
    double sum = 0;
    for (final p in _products) {
      final qty = _cart[p.id] ?? 0;
      if (qty > 0) {
        sum += qty * p.effectivePrice(isWholesale: _isWholesale, qty: qty);
      }
    }
    return sum;
  }

  double get _total => (_subtotal - _discount).clamp(0, double.infinity).toDouble();

  double get _changeDue {
    final paid = double.tryParse(_paidCtrl.text.trim()) ?? 0;
    return (paid - _total).clamp(0, double.infinity).toDouble();
  }

  Future<void> _completeSale() async {
    if (_cart.isEmpty) return;
    final items = <OrderItem>[];
    for (final p in _products) {
      final qty = _cart[p.id] ?? 0;
      if (qty > 0) {
        items.add(
          OrderItem(
            productId: p.id!,
            productName: p.displayName,
            quantity: qty,
            unitBuyPrice: p.buyPrice,
            unitSellPrice: p.effectivePrice(isWholesale: _isWholesale, qty: qty),
          ),
        );
      }
    }
    final orderId = await FbSalesDatabase.instance.createDirectPosSale(
      items,
      discountAmount: _discount,
      paymentMethod: _paymentMethod,
    );
    HapticFeedback.mediumImpact();
    if (!mounted) return;
    final receiptOrder = SalesOrder(
      id: orderId,
      customerName: 'زبون المحل (كاشير)',
      phone: '-',
      wilaya: '19 - سطيف (العلمة)',
      deliveryType: DeliveryType.local,
      courierName: 'مباشر',
      discountAmount: _discount,
      paymentMethod: _paymentMethod,
      status: OrderStatus.delivered,
      totalAmount: _total,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      items: items,
    );
    setState(() {
      _cart.clear();
      _discountCtrl.text = '0';
      _paidCtrl.clear();
    });
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('تم تسجيل البيع الفوري وخصم المخزون!'),
        action: SnackBarAction(
          label: 'طباعة تيكيه 80mm',
          onPressed: () => BonLivraisonPdfService.printOrShareOrder(
            receiptOrder,
            isThermal80: true,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('كاشير المحل السريع'),
          actions: [
            IconButton(
              onPressed: _scan,
              icon: const Icon(Icons.qr_code_scanner),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      children: [
                        'الكل',
                        ..._products.map((p) => p.category).where((c) => c.trim().isNotEmpty).toSet(),
                      ].map((cat) {
                        return Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ChoiceChip(
                            label: Text(cat, style: const TextStyle(fontSize: 12)),
                            selected: _selectedCat == cat,
                            onSelected: (_) => setState(() => _selectedCat = cat),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final visiblePos = _selectedCat == 'الكل'
                            ? _products
                            : _products.where((p) => p.category == _selectedCat).toList();
                        return GridView.builder(
                      padding: const EdgeInsets.all(10),
                      itemCount: visiblePos.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 1.3,
                      ),
                      itemBuilder: (context, idx) {
                        final p = visiblePos[idx];
                        final qty = _cart[p.id] ?? 0;
                        return InkWell(
                          onTap: () => _add(p),
                          child: Card(
                            color: qty > 0 ? Colors.indigo.shade50 : null,
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    p.displayName,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  Text('${p.sellPrice.toStringAsFixed(0)} دج'),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('المتاح: ${p.stockAvailable}',
                                          style: const TextStyle(fontSize: 12)),
                                      if (qty > 0)
                                        Text('× $qty',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Colors.indigo)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                      },
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    color: Theme.of(context).colorScheme.surface,
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ChoiceChip(
                                  label: const Text('كاش', style: TextStyle(fontSize: 11.5)),
                                  selected: _paymentMethod == 'cash',
                                  onSelected: (_) => setState(() => _paymentMethod = 'cash'),
                                ),
                                const SizedBox(width: 4),
                                ChoiceChip(
                                  label: const Text('BaridiMob', style: TextStyle(fontSize: 11.5)),
                                  selected: _paymentMethod == 'baridimob',
                                  onSelected: (_) => setState(() => _paymentMethod = 'baridimob'),
                                ),
                                const SizedBox(width: 8),
                                ActionChip(
                                  label: const Text('بالضبط', style: TextStyle(fontSize: 11.5)),
                                  onPressed: () => setState(() => _paidCtrl.text = _total.toStringAsFixed(0)),
                                ),
                                ...[1000, 2000, 5000].map((amt) => Padding(
                                  padding: const EdgeInsets.only(right: 4),
                                  child: ActionChip(
                                    label: Text('$amt دج', style: const TextStyle(fontSize: 11.5)),
                                    onPressed: () => setState(() => _paidCtrl.text = '$amt'),
                                  ),
                                )),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              FilterChip(
                                selected: _isWholesale,
                                label: const Text('جملة', style: TextStyle(fontSize: 12)),
                                onSelected: (v) => setState(() => _isWholesale = v),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextField(
                                  controller: _discountCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'خصم (دج)',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextField(
                                  controller: _paidCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'المدفوع',
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if ((double.tryParse(_paidCtrl.text.trim()) ?? 0) > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                'الباقي للزبون: ${_changeDue.toStringAsFixed(0)} دج',
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'المجموع: ${_total.toStringAsFixed(0)} دج',
                                  style: const TextStyle(
                                      fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                              ),
                              FilledButton.icon(
                                onPressed: _cart.isEmpty ? null : _completeSale,
                                icon: const Icon(Icons.check),
                                label: const Text('بيع فوري'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// ==================== 2. BUNDLES (PACKS) ====================

class BundlesScreen extends StatefulWidget {
  const BundlesScreen({super.key});

  @override
  State<BundlesScreen> createState() => _BundlesScreenState();
}

class _BundlesScreenState extends State<BundlesScreen> {
  List<ProductBundle> _bundles = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await FbSalesDatabase.instance.getBundles();
    if (!mounted) return;
    setState(() => _bundles = list);
  }

  Future<void> _createBundleDialog() async {
    final products = await FbSalesDatabase.instance.getAllProducts();
    if (!mounted || products.isEmpty) return;

    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final selected = <int, int>{};

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setD) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إنشاء باقة (Pack) جديدة'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'اسم الباقة'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'سعر العرض (دج)'),
                    ),
                    const SizedBox(height: 10),
                    ...products.map((p) {
                      final checked = (selected[p.id] ?? 0) > 0;
                      return CheckboxListTile(
                        value: checked,
                        title: Text(p.displayName),
                        onChanged: (v) {
                          setD(() {
                            if (v == true) {
                              selected[p.id!] = 1;
                            } else {
                              selected.remove(p.id);
                            }
                          });
                        },
                      );
                    }),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () async {
                  final price = double.tryParse(priceCtrl.text.trim()) ?? 0;
                  if (nameCtrl.text.trim().isEmpty || selected.isEmpty) return;
                  final items = selected.entries.map((e) {
                    final prod = products.firstWhere((p) => p.id == e.key);
                    return BundleItem(
                      productId: prod.id!,
                      productName: prod.displayName,
                      quantity: e.value,
                      unitBuyPrice: prod.buyPrice,
                    );
                  }).toList();
                  await FbSalesDatabase.instance
                      .createBundle(nameCtrl.text.trim(), price, items);
                  if (context.mounted) Navigator.pop(context, true);
                },
                child: const Text('حفظ الباقة'),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الباقات والعروض (Packs)')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _createBundleDialog,
          icon: const Icon(Icons.add),
          label: const Text('باقة جديدة'),
        ),
        body: _bundles.isEmpty
            ? const Center(child: Text('لا توجد باقات بعد.'))
            : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _bundles.length,
                itemBuilder: (context, idx) {
                  final b = _bundles[idx];
                  return Card(
                    child: ListTile(
                      title: Text(b.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        b.items.map((i) => '${i.productName} × ${i.quantity}').join(' + '),
                      ),
                      trailing: Text('${b.bundlePrice.toStringAsFixed(0)} دج',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

// ==================== 3. DEBTS / CREDIT ====================

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  List<DebtRecord> _debts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await FbSalesDatabase.instance.getDebts();
    if (!mounted) return;
    setState(() => _debts = list);
  }

  Future<void> _addDebtDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String type = 'client';

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setD) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تسجيل دين / كريدي'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: type,
                  items: const [
                    DropdownMenuItem(value: 'client', child: Text('دين على زبون')),
                    DropdownMenuItem(value: 'supplier', child: Text('دين لمورّد')),
                  ],
                  onChanged: (v) {
                    if (v != null) setD(() => type = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'الاسم')),
                const SizedBox(height: 8),
                TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'الهاتف')),
                const SizedBox(height: 8),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'المبلغ (دج)'),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
              FilledButton(
                onPressed: () async {
                  final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                  if (nameCtrl.text.trim().isEmpty || amt <= 0) return;
                  await FbSalesDatabase.instance.insertDebt(
                    DebtRecord(
                      personName: nameCtrl.text.trim(),
                      phone: phoneCtrl.text.trim(),
                      type: type,
                      totalAmount: amt,
                      createdAt: DateTime.now(),
                    ),
                  );
                  if (context.mounted) Navigator.pop(context, true);
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _payPart(DebtRecord debt) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('تسجيل دفعة لـ ${debt.personName}'),
          content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'المبلغ المدفوع (المتبقي: ${debt.remaining.toStringAsFixed(0)} دج)',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                final val = double.tryParse(ctrl.text.trim()) ?? 0;
                if (val <= 0) return;
                await FbSalesDatabase.instance.addDebtPayment(debt.id!, val);
                if (context.mounted) Navigator.pop(context, true);
              },
              child: const Text('تأكيد'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الديون والكريدي')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _addDebtDialog,
          icon: const Icon(Icons.add),
          label: const Text('إضافة دين'),
        ),
        body: _debts.isEmpty
            ? const Center(child: Text('لا توجد ديون مسجلة.'))
            : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _debts.length,
                itemBuilder: (context, idx) {
                  final d = _debts[idx];
                  return Card(
                    child: ListTile(
                      title: Text('${d.personName} (${d.type == 'client' ? 'زبون' : 'مورّد'})'),
                      subtitle: Text(
                        'الإجمالي: ${d.totalAmount.toStringAsFixed(0)} دج | المتبقي: ${d.remaining.toStringAsFixed(0)} دج',
                      ),
                      trailing: d.remaining > 0
                          ? TextButton(
                              onPressed: () => _payPart(d),
                              child: const Text('تسديد'),
                            )
                          : const Icon(Icons.check_circle, color: Colors.green),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

// ==================== 4. CASH CLOSURE ====================

class CashClosureScreen extends StatefulWidget {
  const CashClosureScreen({super.key});

  @override
  State<CashClosureScreen> createState() => _CashClosureScreenState();
}

class _CashClosureScreenState extends State<CashClosureScreen> {
  double _expected = 0;
  List<CashClosure> _history = [];
  final _actualCtrl = TextEditingController();
  final _withdrawCtrl = TextEditingController(text: '0');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final exp = await FbSalesDatabase.instance.getTodayDeliveredCash();
    final hist = await FbSalesDatabase.instance.getCashClosures();
    if (!mounted) return;
    setState(() {
      _expected = exp;
      _history = hist;
    });
  }

  Future<void> _saveClosure() async {
    final actual = double.tryParse(_actualCtrl.text.trim()) ?? 0;
    final withdraw = double.tryParse(_withdrawCtrl.text.trim()) ?? 0;
    await FbSalesDatabase.instance.insertCashClosure(
      CashClosure(
        date: DateTime.now(),
        expectedCash: _expected,
        actualCash: actual,
        personalWithdrawal: withdraw,
      ),
    );
    _actualCtrl.clear();
    _withdrawCtrl.text = '0';
    _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ إغلاق الصندوق اليومي.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('إغلاق الصندوق اليومي')),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Text(
                      'مبيعات اليوم المسلّمة المتوقعة: ${_expected.toStringAsFixed(0)} دج',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _actualCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'المبلغ الفعلي في الصندوق (دج)'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _withdrawCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'السحوبات الشخصية اليوم (دج)'),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _saveClosure,
                      child: const Text('حفظ إغلاق اليوم'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            ..._history.map((c) => Card(
                  child: ListTile(
                    title: Text('${c.date.year}-${c.date.month}-${c.date.day}'),
                    subtitle: Text(
                      'المتوقع: ${c.expectedCash.toStringAsFixed(0)} | الفعلي: ${c.actualCash.toStringAsFixed(0)} | السحب: ${c.personalWithdrawal.toStringAsFixed(0)}',
                    ),
                    trailing: Text(
                      'الفرق: ${c.difference.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: c.difference == 0 ? Colors.green : Colors.orange,
                      ),
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }
}

// ==================== 5. QUICK REPLIES ====================

class QuickRepliesScreen extends StatefulWidget {
  const QuickRepliesScreen({super.key});

  @override
  State<QuickRepliesScreen> createState() => _QuickRepliesScreenState();
}

class _QuickRepliesScreenState extends State<QuickRepliesScreen> {
  List<Map<String, dynamic>> _replies = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await FbSalesDatabase.instance.getQuickReplies();
    if (!mounted) return;
    setState(() => _replies = list);
  }

  Future<void> _addReply() async {
    final tCtrl = TextEditingController();
    final bCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إضافة قالب رد سريع'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: tCtrl, decoration: const InputDecoration(labelText: 'العنوان')),
              const SizedBox(height: 8),
              TextField(controller: bCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'نص الرسالة')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                if (tCtrl.text.trim().isEmpty || bCtrl.text.trim().isEmpty) return;
                await FbSalesDatabase.instance.insertQuickReply(tCtrl.text.trim(), bCtrl.text.trim());
                if (context.mounted) Navigator.pop(context, true);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('مكتبة الردود السريعة')),
        floatingActionButton: FloatingActionButton(
          onPressed: _addReply,
          child: const Icon(Icons.add),
        ),
        body: ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: _replies.length,
          itemBuilder: (context, idx) {
            final r = _replies[idx];
            return Card(
              child: ListTile(
                title: Text(r['title'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(r['body'] as String),
                trailing: IconButton(
                  icon: const Icon(Icons.copy),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: r['body'] as String));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم نسخ الرد للصقه في فيسبوك')),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ==================== 6. WILAYA RATES ====================

class WilayaRatesScreen extends StatefulWidget {
  const WilayaRatesScreen({super.key});

  @override
  State<WilayaRatesScreen> createState() => _WilayaRatesScreenState();
}

class _WilayaRatesScreenState extends State<WilayaRatesScreen> {
  List<WilayaRate> _rates = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await FbSalesDatabase.instance.getWilayaRates();
    if (!mounted) return;
    setState(() => _rates = list);
  }

  Future<void> _editRate(WilayaRate w) async {
    final homeCtrl = TextEditingController(text: w.homeFee.toStringAsFixed(0));
    final deskCtrl = TextEditingController(text: w.deskFee.toStringAsFixed(0));
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(w.displayName),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: homeCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'توصيل للمنزل (دج)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: deskCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'توصيل للمكتب (دج)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                final h = double.tryParse(homeCtrl.text.trim()) ?? w.homeFee;
                final d = double.tryParse(deskCtrl.text.trim()) ?? w.deskFee;
                await FbSalesDatabase.instance.updateWilayaRate(w.code, h, d);
                if (context.mounted) Navigator.pop(context, true);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('أسعار توصيل الـ 58 ولاية')),
        body: ListView.builder(
          itemCount: _rates.length,
          itemBuilder: (context, idx) {
            final w = _rates[idx];
            return ListTile(
              title: Text(w.displayName),
              subtitle: Text(
                'منزل: ${w.homeFee.toStringAsFixed(0)} دج  |  مكتب: ${w.deskFee.toStringAsFixed(0)} دج',
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _editRate(w),
            );
          },
        ),
      ),
    );
  }
}
