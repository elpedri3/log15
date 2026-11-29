import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'app_locale.dart';
import 'barcode_labels_pdf.dart';
import 'barcode_scanner_screen.dart';
import 'online_barcode_lookup.dart';
import 'visual_matcher.dart';
import 'fb_sales_database.dart';
import 'fb_sales_models.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<Product> _products = [];
  InventoryValuation? _valuation;
  bool _isLoading = true;
  bool _onlyLowStock = false;
  String _searchQuery = '';
  bool _hideBuyPrices = false;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    final items = await FbSalesDatabase.instance.getAllProducts();
    final val = await FbSalesDatabase.instance.getInventoryValuation();
    final pin = await FbSalesDatabase.instance.getPinCode();
    if (!mounted) return;
    setState(() {
      _products = items;
      _valuation = val;
      _hideBuyPrices = pin != null;
      _isLoading = false;
    });
  }

  Future<void> _recognizeByPhoto() async {
    final matched = await VisualProductMatcher.captureAndMatch(context, _products);
    if (matched != null && mounted) {
      await _showScannedProductDetails(matched);
    }
  }

  Future<void> _scanBarcodeAndLookup() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const BarcodeScannerScreen(
          title: 'مسح باركود لمعرفة السعر أو الإضافة',
        ),
      ),
    );
    if (code == null || !mounted) return;

    final found = await FbSalesDatabase.instance.getProductByBarcode(code);
    if (!mounted) return;

    if (found != null) {
      await _showScannedProductDetails(found);
    } else {
      final online = await OnlineBarcodeLookup.lookup(code);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            online != null
                ? 'تم العثور على "${online.name}" أونلاين! أدخل السعر والكمية.'
                : 'باركود جديد ($code): أضف اسم المنتوج وأسعاره مرة واحدة.',
          ),
        ),
      );
      await _openProductDialog(
        prefilledBarcode: code,
        prefilledName: online?.name,
        prefilledCategory: online?.category,
      );
    }
  }

  Future<void> _showScannedProductDetails(Product product) async {
    final margin = product.sellPrice - product.buyPrice;
    await showDialog<void>(
      context: context,
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text(product.displayName),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (product.barcode != null)
                  Text('الباركود: ${product.barcode}', style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 10),
                if (!_hideBuyPrices)
                  Text(
                    'سعر الشراء (بشحال تشريه): ${product.buyPrice.toStringAsFixed(0)} دج',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                const SizedBox(height: 6),
                Text(
                  'سعر البيع (بشحال تبيعو): ${product.sellPrice.toStringAsFixed(0)} دج',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                if (!_hideBuyPrices) ...[
                  const SizedBox(height: 6),
                  Text(
                    'الربح في القطعة: ${margin.toStringAsFixed(0)} دج',
                    style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
                  ),
                ],
                const SizedBox(height: 6),
                Text('الكمية المتاحة: ${product.stockAvailable}'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _openProductDialog(existing: product);
                },
                child: const Text('تعديل'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openProductDialog({
    Product? existing,
    String? prefilledBarcode,
    String? prefilledName,
    String? prefilledCategory,
  }) async {
    final barcodeCtrl =
        TextEditingController(text: existing?.barcode ?? prefilledBarcode ?? '');
    final nameCtrl = TextEditingController(text: existing?.name ?? prefilledName ?? '');
    final variantCtrl = TextEditingController(text: existing?.variant ?? '');
    final catCtrl = TextEditingController(text: existing?.category ?? prefilledCategory ?? '');
    final supplierCtrl = TextEditingController(text: existing?.supplierName ?? '');
    final expiryCtrl = TextEditingController(text: existing?.expiryDate ?? '');
    final buyCtrl = TextEditingController(
      text: existing != null ? existing.buyPrice.toStringAsFixed(0) : '',
    );
    final sellCtrl = TextEditingController(
      text: existing != null ? existing.sellPrice.toStringAsFixed(0) : '',
    );
    final wholesaleCtrl = TextEditingController(
      text: existing != null && existing.wholesalePrice > 0 ? existing.wholesalePrice.toStringAsFixed(0) : '',
    );
    final wholesaleMinCtrl = TextEditingController(
      text: existing != null ? existing.wholesaleMinQty.toString() : '3',
    );
    final stockCtrl = TextEditingController(
      text: existing != null ? '${existing.stockAvailable}' : '0',
    );
    final alertCtrl = TextEditingController(
      text: existing != null ? '${existing.minAlert}' : '3',
    );
    String? imagePath = existing?.imagePath;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: Text(existing == null ? 'إضافة منتج جديد' : 'تعديل المنتج'),
                content: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final picker = ImagePicker();
                                  final file = await picker.pickImage(
                                    source: ImageSource.gallery,
                                    maxWidth: 600,
                                  );
                                  if (file != null) {
                                    setDialogState(() => imagePath = file.path);
                                  }
                                },
                                icon: const Icon(Icons.photo_library_outlined),
                                label: Text(
                                  imagePath == null ? 'صورة المنتج' : 'تغيير الصورة',
                                ),
                              ),
                            ),
                            if (imagePath != null) ...[
                              const SizedBox(width: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Image.file(
                                  File(imagePath!),
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const Icon(Icons.image),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: barcodeCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'الباركود (اختياري)',
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () async {
                                final code = await Navigator.of(context).push<String>(
                                  MaterialPageRoute(
                                    builder: (_) => const BarcodeScannerScreen(),
                                  ),
                                );
                                if (code != null) {
                                  barcodeCtrl.text = code;
                                }
                              },
                              icon: const Icon(Icons.qr_code_scanner),
                              tooltip: 'مسح بالكاميرا',
                            ),
                          ],
                        ),
                        TextFormField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(labelText: 'اسم المنتج'),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: variantCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'الحجم / اللون (مثلاً 100ml)',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: catCtrl,
                                decoration: const InputDecoration(labelText: 'التصنيف'),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: supplierCtrl,
                                decoration: const InputDecoration(labelText: 'المورّد'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: expiryCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'الصلاحية (YYYY-MM-DD)',
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: buyCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'سعر الشراء (دج)',
                                ),
                                validator: (v) =>
                                    double.tryParse(v?.trim() ?? '') == null
                                        ? 'رقم غير صالح'
                                        : null,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: sellCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'سعر البيع (دج)',
                                ),
                                validator: (v) =>
                                    double.tryParse(v?.trim() ?? '') == null
                                        ? 'رقم غير صالح'
                                        : null,
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 6,
                          children: [25, 35, 50].map((pct) {
                            return ActionChip(
                              label: Text('+$pct%', style: const TextStyle(fontSize: 11.5)),
                              onPressed: () {
                                final buy = double.tryParse(buyCtrl.text.trim()) ?? 0;
                                if (buy <= 0) return;
                                sellCtrl.text = (buy * (1 + pct / 100)).round().toString();
                                wholesaleCtrl.text = (buy * (1 + (pct - 10) / 100)).round().toString();
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: wholesaleCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'سعر الجملة (اختياري)',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: wholesaleMinCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'أقل كمية',
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: stockCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'الكمية المتاحة',
                                ),
                                validator: (v) =>
                                    int.tryParse(v?.trim() ?? '') == null
                                        ? 'رقم غير صالح'
                                        : null,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: alertCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'حد التنبيه',
                                ),
                              ),
                            ),
                          ],
                        ),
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
                      if (!formKey.currentState!.validate()) return;
                      final computedSig = imagePath != null
                          ? await VisualProductMatcher.computeSignature(imagePath!)
                          : existing?.imageSig;
                      final product = Product(
                        id: existing?.id,
                        barcode: barcodeCtrl.text.trim().isEmpty
                            ? null
                            : barcodeCtrl.text.trim(),
                        name: nameCtrl.text.trim(),
                        category: catCtrl.text.trim(),
                        variant: variantCtrl.text.trim(),
                        supplierName: supplierCtrl.text.trim(),
                        expiryDate: expiryCtrl.text.trim().isEmpty
                            ? null
                            : expiryCtrl.text.trim(),
                        imagePath: imagePath,
                        imageSig: computedSig,
                        buyPrice: double.parse(buyCtrl.text.trim()),
                        sellPrice: double.parse(sellCtrl.text.trim()),
                              wholesalePrice: double.tryParse(wholesaleCtrl.text.trim()) ?? 0,
                              wholesaleMinQty: int.tryParse(wholesaleMinCtrl.text.trim()) ?? 3,
                        stockAvailable: int.parse(stockCtrl.text.trim()),
                        stockReserved: existing?.stockReserved ?? 0,
                        minAlert: int.tryParse(alertCtrl.text.trim()) ?? 3,
                      );

                      if (existing == null) {
                        await FbSalesDatabase.instance.insertProduct(product);
                      } else {
                        await FbSalesDatabase.instance.updateProduct(product);
                      }
                      if (context.mounted) Navigator.pop(context, true);
                    },
                    child: const Text('حفظ'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (saved == true) {
      _loadProducts();
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchQuery.trim().toLowerCase();
    final visibleProducts = _products.where((p) {
      if (_onlyLowStock && !(p.isLowStock || p.isExpiringSoon)) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          p.variant.toLowerCase().contains(q) ||
          (p.barcode ?? '').toLowerCase().contains(q);
    }).toList();
    final alertCount =
        _products.where((p) => p.isLowStock || p.isExpiringSoon).length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('إدارة المخزون'),
          actions: [
            IconButton(
              onPressed: _recognizeByPhoto,
              icon: const Icon(Icons.camera_alt_outlined),
              tooltip: AppLang.tr('تعرف على المنتج بالصورة', 'Reconnaître par photo'),
            ),
            IconButton(
              onPressed: _scanBarcodeAndLookup,
              icon: const Icon(Icons.qr_code_scanner),
              tooltip: AppLang.tr('مسح باركود بالكاميرا', 'Scanner code-barres'),
            ),
            IconButton(
              onPressed: _products.isEmpty
                  ? null
                  : () => BarcodeLabelsPdf.shareOrPrintStickers(products: _products),
              icon: const Icon(Icons.qr_code_2),
              tooltip: 'طباعة ملصقات الباركود A4',
            ),
            IconButton(
              onPressed: _showStockMovementsDialog,
              icon: const Icon(Icons.history_edu),
              tooltip: 'سجل حركة المخزون',
            ),
            IconButton(
              onPressed: _loadProducts,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openProductDialog(),
          icon: const Icon(Icons.add),
          label: const Text('إضافة منتج'),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  if (_valuation != null && !AppLang.isStaffMode.value)
                    Container(
                      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF5A1846).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFEAD2D8)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('رأس المال المجمّد (شراء)', style: TextStyle(fontSize: 11, color: Colors.grey)),
                              Text('${_valuation!.totalCostValue.toStringAsFixed(0)} دج',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('القيمة المتوقعة للبيع', style: TextStyle(fontSize: 11, color: Colors.grey)),
                              Text('${_valuation!.totalRetailValue.toStringAsFixed(0)} دج (${_valuation!.totalUnits} قطعة)',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.green)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                    child: TextField(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: AppLang.tr(
                          'ابحث بالاسم، الصنف، أو الباركود...',
                          'Rechercher par nom, catégorie ou code-barres...',
                        ),
                        isDense: true,
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                    child: Row(
                      children: [
                        FilterChip(
                          selected: !_onlyLowStock,
                          label: Text('الكل (${_products.length})'),
                          onSelected: (_) =>
                              setState(() => _onlyLowStock = false),
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          selected: _onlyLowStock,
                          label: Text('تنبيهات ($alertCount)'),
                          onSelected: (_) =>
                              setState(() => _onlyLowStock = true),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: visibleProducts.isEmpty
                        ? const Center(child: Text('لا توجد منتجات مطابقة.'))
                        : RefreshIndicator(
                            onRefresh: _loadProducts,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
                              itemCount: visibleProducts.length,
                              itemBuilder: (context, index) =>
                                  _buildProductCard(visibleProducts[index]),
                            ),
                          ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildProductCard(Product product) {
    final unitMargin = product.sellPrice - product.buyPrice;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        trailing: IconButton(
          icon: const Icon(Icons.exposure, color: Colors.indigo),
          tooltip: 'تعديل كمية (تالف / عينة / جرد)',
          onPressed: () => _showAdjustStockDialog(product),
        ),
        onTap: () => _openProductDialog(existing: product),
        leading: (product.imagePath != null &&
                File(product.imagePath!).existsSync())
            ? ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(product.imagePath!),
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const Icon(Icons.inventory_2_outlined),
                ),
              )
            : null,
        title: Row(
          children: [
            Expanded(
              child: Text(
                product.displayName,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            if (product.isExpiringSoon)
              Container(
                margin: const EdgeInsets.only(left: 4),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'صلاحية قريبة',
                  style: TextStyle(fontSize: 10.5, color: Colors.deepOrange),
                ),
              ),
            if (product.isLowStock)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'قرب ينفد',
                  style: TextStyle(fontSize: 10.5, color: Colors.red),
                ),
              ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text('المتاح: ${product.stockAvailable}'),
              Text('في الطريق: ${product.stockReserved}'),
              if (!_hideBuyPrices)
                if (!AppLang.isStaffMode.value) Text('الشراء: ${product.buyPrice.toStringAsFixed(0)} دج'),
              Text('البيع: ${product.sellPrice.toStringAsFixed(0)} دج'),
              if (!_hideBuyPrices)
                Text(
                  'الهامش: ${unitMargin.toStringAsFixed(0)} دج',
                  style: const TextStyle(color: Colors.green),
                ),
            ],
          ),
        ),
        trailing: const Icon(Icons.edit_outlined),
      ),
    );
  }

  Future<void> _showStockMovementsDialog() async {
    final movements = await FbSalesDatabase.instance.getStockMovements();
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        builder: (context, scrollCtrl) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text('سجل حركة المخزون والجرد', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            ),
            const Divider(height: 1),
            Expanded(
              child: movements.isEmpty
                  ? const Center(child: Text('لا توجد حركات مسجلة بعد.'))
                  : ListView.builder(
                      controller: scrollCtrl,
                      itemCount: movements.length,
                      itemBuilder: (context, i) {
                        final m = movements[i];
                        final isAdd = m.changeQty >= 0;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isAdd ? Colors.green.shade100 : Colors.red.shade100,
                            child: Text(
                              '${isAdd ? '+' : ''}${m.changeQty}',
                              style: TextStyle(
                                color: isAdd ? Colors.green.shade800 : Colors.red.shade800,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          title: Text('${m.productName} — ${m.reason}'),
                          subtitle: Text('${m.createdAt.toString().substring(0, 16)} ${m.notes.isNotEmpty ? "• ${m.notes}" : ""}'),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }


  Future<void> _showAdjustStockDialog(Product product) async {
    if (product.id == null) return;
    final qtyCtrl = TextEditingController(text: '1');
    final notesCtrl = TextEditingController();
    String reason = 'تالف / كسر';
    bool isSubtract = true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text('تعديل مخزون: ${product.displayName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('خصم (-)')),
                  ButtonSegment(value: false, label: Text('إضافة (+)')),
                ],
                selected: {isSubtract},
                onSelectionChanged: (s) => setD(() {
                  isSubtract = s.first;
                  reason = isSubtract ? 'تالف / كسر' : 'توريد / جرد';
                }),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: reason,
                decoration: const InputDecoration(labelText: 'السبب'),
                items: (isSubtract
                        ? ['تالف / كسر', 'عينة مجانية / إشهار', 'عجز في الجرد']
                        : ['توريد / شراء جديد', 'فائض في الجرد', 'إرجاع يدوي'])
                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setD(() => reason = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'الكمية'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ الحركة')),
          ],
        ),
      ),
    );

    if (ok != true) return;
    final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
    if (qty <= 0) return;
    await FbSalesDatabase.instance.adjustProductStock(
      productId: product.id!,
      changeQty: isSubtract ? -qty : qty,
      reason: reason,
      notes: notesCtrl.text.trim(),
    );
    await _loadProducts();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تسجيل حركة المخزون بنجاح.')),
    );
  }

}
