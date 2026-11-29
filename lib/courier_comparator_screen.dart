import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_locale.dart';
import 'fb_sales_database.dart';
import 'wilayas_data.dart';

class CourierComparatorScreen extends StatefulWidget {
  final String? initialWilaya;
  const CourierComparatorScreen({super.key, this.initialWilaya});

  @override
  State<CourierComparatorScreen> createState() =>
      _CourierComparatorScreenState();
}

class _CourierComparatorScreenState extends State<CourierComparatorScreen> {
  late AlgerianWilaya _selectedWilaya;
  bool _sortByDesk = false;
  String _searchQuery = '';
  Map<String, Map<String, double>> _customRates = {};

  @override
  void initState() {
    super.initState();
    _selectedWilaya = algerianWilayas.firstWhere(
      (w) =>
          widget.initialWilaya != null &&
          (widget.initialWilaya == w.displayName ||
              widget.initialWilaya!.contains(w.name)),
      orElse: () => algerianWilayas.firstWhere((w) => w.code == 16),
    );
    _loadCustomRates();
  }

  Future<void> _loadCustomRates() async {
    final rates = await FbSalesDatabase.instance.getCustomCourierRates();
    if (mounted) setState(() => _customRates = rates);
  }

  List<CourierWilayaQuote> _resolvedQuotes() {
    final base = getCourierQuotesForWilaya(
      _selectedWilaya,
      sortByDesk: _sortByDesk,
    );
    final merged = base.map((q) {
      final key = '${_selectedWilaya.code}|${q.company.name}';
      final custom = _customRates[key];
      if (custom != null) {
        return CourierWilayaQuote(
          company: q.company,
          homeFee: custom['home'] ?? q.homeFee,
          deskFee: custom['desk'] ?? q.deskFee,
        );
      }
      return q;
    }).toList();

    merged.sort((a, b) => _sortByDesk
        ? a.deskFee.compareTo(b.deskFee)
        : a.homeFee.compareTo(b.homeFee));
    return merged;
  }

  Future<void> _editRateDialog(CourierWilayaQuote quote) async {
    final homeCtrl = TextEditingController(text: quote.homeFee.toStringAsFixed(0));
    final deskCtrl = TextEditingController(text: quote.deskFee.toStringAsFixed(0));

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${quote.company.name} — ${_selectedWilaya.displayName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: homeCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: AppLang.tr('سعر التوصيل للمنزل (دج)', 'Tarif Domicile (DA)'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: deskCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: AppLang.tr('سعر التوصيل للمكتب Stop Desk (دج)', 'Tarif Stop Desk (DA)'),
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
            child: Text(AppLang.tr('حفظ السعر', 'Enregistrer')),
          ),
        ],
      ),
    );

    if (ok != true) return;
    final h = double.tryParse(homeCtrl.text.trim()) ?? quote.homeFee;
    final d = double.tryParse(deskCtrl.text.trim()) ?? quote.deskFee;
    await FbSalesDatabase.instance.saveCustomCourierRate(
      _selectedWilaya.code,
      quote.company.name,
      h,
      d,
    );
    await _loadCustomRates();
  }

  Future<void> _openGoogleMaps(String courierName) async {
    final url = buildCourierMapsUrl(courierName, _selectedWilaya.name);
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLang.tr(
            'تعذر فتح خرائط غوغل',
            'Impossible d’ouvrir Google Maps',
          )),
        ),
      );
    }
  }

  Future<void> _shareOfficeViaWhatsApp(CourierWilayaQuote quote) async {
    final mapsUrl =
        buildCourierMapsUrl(quote.company.name, _selectedWilaya.name);
    final text = Uri.encodeComponent(
      'مكتب ${quote.company.name} في ولاية ${_selectedWilaya.displayName}:\n'
      '• للمكتب (Stop Desk): ${quote.deskFee.toStringAsFixed(0)} دج\n'
      '• للمنزل: ${quote.homeFee.toStringAsFixed(0)} دج\n'
      '📍 الموقع على الخريطة: $mapsUrl',
    );
    final uri = Uri.parse('https://wa.me/?text=$text');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final quotes = _resolvedQuotes();
    final filteredWilayas = algerianWilayas.where((w) {
      if (_searchQuery.trim().isEmpty) return true;
      return w.displayName.contains(_searchQuery.trim()) ||
          w.name.contains(_searchQuery.trim());
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLang.tr(
          'مقارن شركات التوصيل (58 ولاية)',
          'Comparateur Livraison (58 Wilayas)',
        )),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            color: Theme.of(context).colorScheme.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: AppLang.tr(
                      'ابحث عن الولاية بالاسم أو الرقم (مثلاً: سطيف، 16)...',
                      'Rechercher une wilaya (ex: Sétif, 16)...',
                    ),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<AlgerianWilaya>(
                  value: filteredWilayas.contains(_selectedWilaya)
                      ? _selectedWilaya
                      : (filteredWilayas.isNotEmpty
                          ? filteredWilayas.first
                          : _selectedWilaya),
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: AppLang.tr('الولاية المختارة', 'Wilaya'),
                    prefixIcon: const Icon(Icons.location_on_outlined),
                    isDense: true,
                  ),
                  items: (filteredWilayas.isEmpty
                          ? algerianWilayas
                          : filteredWilayas)
                      .map((w) => DropdownMenuItem(
                            value: w,
                            child: Text(w.displayName),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedWilaya = val);
                  },
                ),
                const SizedBox(height: 10),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      icon: const Icon(Icons.home_outlined),
                      label: Text(AppLang.tr('ترتيب: توصيل للمنزل', 'Tri: Domicile')),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: const Icon(Icons.store_mall_directory_outlined),
                      label: Text(AppLang.tr('ترتيب: مكتب (Stop Desk)', 'Tri: Stop Desk')),
                    ),
                  ],
                  selected: {_sortByDesk},
                  onSelectionChanged: (s) =>
                      setState(() => _sortByDesk = s.first),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Text(
              AppLang.tr(
                'ملاحظة: الأسعار مرتبة من الأرخص للأغلى؛ يمكنك تعديل السعر لحفظ تسعيرة عقدك.',
                'Tarifs triés du moins cher au plus cher. Appuyez sur modifier pour enregistrer vos tarifs.',
              ),
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
              itemCount: quotes.length,
              itemBuilder: (context, index) {
                final q = quotes[index];
                final isCheapest = index == 0;
                return Card(
                  elevation: isCheapest ? 3 : 1,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: isCheapest
                          ? Colors.green
                          : Colors.grey.withValues(alpha: 0.2),
                      width: isCheapest ? 1.5 : 1,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor:
                                  q.company.color.withValues(alpha: 0.14),
                              child: Icon(
                                q.company.icon,
                                color: q.company.color,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        q.company.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      if (isCheapest) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.green.shade100,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            AppLang.tr('الأرخص', 'Moins cher'),
                                            style: TextStyle(
                                              color: Colors.green.shade800,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    q.company.coverageNote,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => _editRateDialog(q),
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              tooltip: AppLang.tr('تعديل السعر', 'Modifier tarif'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _priceChip(
                                AppLang.tr('للمنزل', 'Domicile'),
                                '${q.homeFee.toStringAsFixed(0)} دج',
                                !_sortByDesk,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _priceChip(
                                AppLang.tr('مكتب Stop Desk', 'Stop Desk'),
                                '${q.deskFee.toStringAsFixed(0)} دج',
                                _sortByDesk,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _openGoogleMaps(q.company.name),
                                icon: const Icon(Icons.map_outlined, size: 18),
                                label: Text(AppLang.tr(
                                  'موقع المكتب (Maps)',
                                  'Bureau (Maps)',
                                )),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filledTonal(
                              onPressed: () => _shareOfficeViaWhatsApp(q),
                              tooltip: AppLang.tr(
                                'مشاركة الموقع والسعر عبر واتساب',
                                'Partager sur WhatsApp',
                              ),
                              icon: const Icon(Icons.share_outlined),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _priceChip(String label, String price, bool highlight) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: highlight
            ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.08)
            : Colors.grey.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          const SizedBox(height: 2),
          Text(
            price,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: highlight ? Theme.of(context).colorScheme.primary : null,
            ),
          ),
        ],
      ),
    );
  }
}
