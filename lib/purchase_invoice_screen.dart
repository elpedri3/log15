import 'package:flutter/material.dart';
import 'app_locale.dart';
import 'fb_sales_database.dart';
import 'fb_sales_models.dart';

class PurchaseInvoiceScreen extends StatefulWidget {
  const PurchaseInvoiceScreen({super.key});

  @override
  State<PurchaseInvoiceScreen> createState() => _PurchaseInvoiceScreenState();
}

class _PurchaseInvoiceScreenState extends State<PurchaseInvoiceScreen> {
  final _supplierCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  List<Product> _products = [];
  List<Map<String, dynamic>> _invoices = [];
  final List<Map<String, dynamic>> _lines = [];
  bool _isCredit = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _supplierCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final prods = await FbSalesDatabase.instance.getAllProducts();
    final invs = await FbSalesDatabase.instance.getPurchaseInvoices();
    if (!mounted) return;
    setState(() {
      _products = prods;
      _invoices = invs;
      _loading = false;
    });
  }

  Future<void> _addProductLineDialog() async {
    if (_products.isEmpty) return;
    Product selected = _products.first;
    final qtyCtrl = TextEditingController(text: '10');
    final buyCtrl = TextEditingController(
      text: selected.buyPrice.toStringAsFixed(0),
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text(AppLang.tr('إضافة منتج للفاتورة', 'Ajouter un produit')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<Product>(
                value: selected,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: AppLang.tr('المنتج', 'Produit'),
                ),
                items: _products
                    .map((p) => DropdownMenuItem(
                          value: p,
                          child: Text(p.displayName),
                        ))
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setD(() {
                      selected = val;
                      buyCtrl.text = val.buyPrice.toStringAsFixed(0);
                    });
                  }
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: AppLang.tr('الكمية الواردة', 'Quantité'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: buyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: AppLang.tr('سعر الشراء للقطعة (دج)', 'Prix d’achat (DA)'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(AppLang.tr('إلغاء', 'Annuler')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(AppLang.tr('إضافة', 'Ajouter')),
            ),
          ],
        ),
      ),
    );

    if (ok != true || selected.id == null) return;
    final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
    final buy = double.tryParse(buyCtrl.text.trim()) ?? 0;
    if (qty <= 0) return;

    setState(() {
      _lines.add({
        'productId': selected.id!,
        'productName': selected.displayName,
        'qty': qty,
        'buyPrice': buy,
      });
    });
  }

  double get _total => _lines.fold<double>(
        0,
        (s, l) => s + ((l['qty'] as int) * (l['buyPrice'] as double)),
      );

  Future<void> _saveInvoice() async {
    final sup = _supplierCtrl.text.trim();
    if (sup.isEmpty || _lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLang.tr(
            'أدخلي اسم المورّد وأضيفي منتجاً واحداً على الأقل.',
            'Entrez le fournisseur et au moins un produit.',
          )),
        ),
      );
      return;
    }

    await FbSalesDatabase.instance.recordPurchaseInvoice(
      supplierName: sup,
      items: _lines,
      isCredit: _isCredit,
      notes: _notesCtrl.text.trim(),
    );

    setState(() {
      _supplierCtrl.clear();
      _notesCtrl.clear();
      _lines.clear();
      _isCredit = false;
    });
    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLang.tr(
          'تم حفظ فاتورة الشراء وتحديث المخزون بنجاح.',
          'Facture d’achat enregistrée et stock mis à jour.',
        )),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLang.tr('فواتير الشراء من المورّدين', 'Factures d’achat')),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _supplierCtrl,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('اسم المورّد / الجملة', 'Fournisseur'),
                            prefixIcon: const Icon(Icons.store_outlined),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _notesCtrl,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('ملاحظات (اختياري)', 'Notes'),
                            prefixIcon: const Icon(Icons.note_outlined),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _isCredit,
                          title: Text(AppLang.tr(
                            'شراء بالكريدي (يُضاف تلقائياً لسجل الديون)',
                            'Achat à crédit (ajouté aux dettes)',
                          )),
                          onChanged: (v) => setState(() => _isCredit = v),
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppLang.tr('السلع المضافة (${_lines.length})', 'Articles (${_lines.length})'),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            OutlinedButton.icon(
                              onPressed: _addProductLineDialog,
                              icon: const Icon(Icons.add),
                              label: Text(AppLang.tr('إضافة سلعة', 'Ajouter')),
                            ),
                          ],
                        ),
                        ..._lines.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final l = entry.value;
                          final lineTotal = (l['qty'] as int) * (l['buyPrice'] as double);
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('${l['productName']} ×${l['qty']}'),
                            subtitle: Text('سعر القطعة: ${(l['buyPrice'] as double).toStringAsFixed(0)} دج'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('${lineTotal.toStringAsFixed(0)} دج',
                                    style: const TextStyle(fontWeight: FontWeight.bold)),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                  onPressed: () => setState(() => _lines.removeAt(idx)),
                                ),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: _saveInvoice,
                          icon: const Icon(Icons.save),
                          label: Text(
                            '${AppLang.tr('حفظ الفاتورة وتوريد المخزون', 'Enregistrer')} (${_total.toStringAsFixed(0)} دج)',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AppLang.tr('آخر فواتير الشراء', 'Dernières factures d’achat'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                ..._invoices.map((inv) {
                  final isCred = ((inv['is_credit'] as int?) ?? 0) == 1;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isCred ? Colors.orange.shade100 : Colors.green.shade100,
                        child: Icon(
                          isCred ? Icons.credit_card : Icons.check,
                          color: isCred ? Colors.orange.shade800 : Colors.green.shade800,
                        ),
                      ),
                      title: Text('${inv['supplier_name']} — ${(inv['total_amount'] as num).toStringAsFixed(0)} دج'),
                      subtitle: Text('${(inv['created_at'] as String).substring(0, 10)} ${isCred ? "• كريدي" : "• خالص"}'),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
