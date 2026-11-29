import 'package:flutter/material.dart';
import 'barcode_scanner_screen.dart';
import 'bon_livraison_pdf.dart';
import 'fb_sales_database.dart';
import 'fb_sales_models.dart';

class ProformaInvoiceScreen extends StatefulWidget {
  const ProformaInvoiceScreen({super.key});

  @override
  State<ProformaInvoiceScreen> createState() => _ProformaInvoiceScreenState();
}

class _ProformaInvoiceScreenState extends State<ProformaInvoiceScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _wilayaCtrl = TextEditingController();
  final _deliveryCtrl = TextEditingController(text: '0');
  final List<OrderItem> _items = [];
  bool _isProformaTitle = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _wilayaCtrl.dispose();
    _deliveryCtrl.dispose();
    super.dispose();
  }

  double get _itemsTotal =>
      _items.fold<double>(0, (sum, i) => sum + i.lineTotal);

  double get _deliveryFee => double.tryParse(_deliveryCtrl.text.trim()) ?? 0;

  double get _grandTotal => _itemsTotal + _deliveryFee;

  Future<void> _scanAndAdd() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const BarcodeScannerScreen(
          title: 'مسح منتج لإضافته مباشرة',
        ),
      ),
    );
    if (code == null || !mounted) return;

    final product = await FbSalesDatabase.instance.getProductByBarcode(code);
    if (!mounted) return;

    if (product != null) {
      setState(() {
        _items.add(
          OrderItem(
            productId: null,
            productName: product.name,
            quantity: 1,
            unitBuyPrice: product.buyPrice,
            unitSellPrice: product.sellPrice,
          ),
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تمت إضافة "${product.name}" مباشرة.')),
      );
    } else {
      await _addItemDialog(initialName: 'منتج ($code)');
    }
  }

  Future<void> _addItemDialog({String initialName = ''}) async {
    final nameCtrl = TextEditingController(text: initialName);
    final qtyCtrl = TextEditingController(text: '1');
    final priceCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final item = await showDialog<OrderItem>(
      context: context,
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إضافة منتج للفاتورة الشكلية'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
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
                          decoration: const InputDecoration(labelText: 'سعر الوحدة (دج)'),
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
                  if (!formKey.currentState!.validate()) return;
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

    if (item != null) {
      setState(() => _items.add(item));
    }
  }

  Future<void> _generatePdf() async {
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أضف منتجاً واحداً على الأقل.')),
      );
      return;
    }
    final now = DateTime.now();
    final order = SalesOrder(
      customerName: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      wilaya: _wilayaCtrl.text.trim(),
      deliveryType: DeliveryType.local,
      deliveryFee: _deliveryFee,
      totalAmount: _grandTotal,
      createdAt: now,
      updatedAt: now,
      items: _items,
    );

    await BonLivraisonPdfService.printOrShareOrder(
      order,
      documentTitle: _isProformaTitle
          ? 'فاتورة شكلية / FACTURE PROFORMA'
          : 'وصل تسليم / BON DE LIVRAISON',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('فاتورة شكلية (بلا مخزون)'),
          actions: [
            IconButton(
              onPressed: _scanAndAdd,
              icon: const Icon(Icons.qr_code_scanner),
              tooltip: 'مسح باركود بالكاميرا',
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: true,
                        label: Text('فاتورة شكلية'),
                        icon: Icon(Icons.receipt_long_outlined),
                      ),
                      ButtonSegment(
                        value: false,
                        label: Text('Bon de Livraison'),
                        icon: Icon(Icons.local_shipping_outlined),
                      ),
                    ],
                    selected: {_isProformaTitle},
                    onSelectionChanged: (v) =>
                        setState(() => _isProformaTitle = v.first),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          TextField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'اسم الزبون (اختياري)',
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  decoration: const InputDecoration(
                                    labelText: 'رقم الهاتف',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _wilayaCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'الولاية',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          TextField(
                            controller: _deliveryCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'مصاريف التوصيل (دج)',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'المنتجات المضافة',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Row(
                        children: [
                          IconButton(
                            onPressed: _scanAndAdd,
                            icon: const Icon(Icons.qr_code_scanner),
                            tooltip: 'مسح بالكاميرا',
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () => _addItemDialog(),
                            icon: const Icon(Icons.add),
                            label: const Text('إضافة يدوية'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Text('امسح باركود منتج بالكاميرا أو أضف منتجاً يدوياً.'),
                      ),
                    )
                  else
                    ..._items.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final item = entry.value;
                      return Card(
                        child: ListTile(
                          title: Text(item.productName ?? ''),
                          subtitle: Text(
                            '${item.quantity} × ${item.unitSellPrice.toStringAsFixed(0)} دج = ${item.lineTotal.toStringAsFixed(0)} دج',
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () => setState(() => _items.removeAt(idx)),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
            Container(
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
                      child: Text(
                        'المجموع: ${_grandTotal.toStringAsFixed(0)} دج',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _generatePdf,
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('توليد PDF'),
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
