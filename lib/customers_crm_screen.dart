import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_locale.dart';
import 'fb_sales_database.dart';
import 'fb_sales_models.dart';

class CustomersCrmScreen extends StatefulWidget {
  const CustomersCrmScreen({super.key});

  @override
  State<CustomersCrmScreen> createState() => _CustomersCrmScreenState();
}

class _CustomersCrmScreenState extends State<CustomersCrmScreen> {
  List<CustomerSummary> _customers = [];
  List<FollowUpCustomer> _followUps = [];
  bool _loading = true;
  String _search = '';
  bool _onlyBlacklist = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await FbSalesDatabase.instance.getCustomerSummaries();
    final fups = await FbSalesDatabase.instance.getFollowUpCustomers();
    if (!mounted) return;
    setState(() {
      _customers = list;
      _followUps = fups;
      _loading = false;
    });
  }

  Future<void> _openWhatsApp(String phone, {String? customText}) async {
    var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0')) {
      digits = '213${digits.substring(1)}';
    }
    final q = customText != null ? '?text=${Uri.encodeComponent(customText)}' : '';
    final uri = Uri.parse('https://wa.me/$digits$q');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _customers.where((c) {
      if (_onlyBlacklist && !c.isBlacklisted) return false;
      if (_search.trim().isEmpty) return true;
      final q = _search.trim().toLowerCase();
      return c.customerName.toLowerCase().contains(q) ||
          c.phone.contains(q) ||
          c.wilaya.toLowerCase().contains(q);
    }).toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppLang.tr('سجل الزبائن (CRM)', 'Clients (CRM)')),
          actions: [
            FilterChip(
              label: Text(AppLang.tr('المحظورون', 'Liste noire')),
              selected: _onlyBlacklist,
              onSelected: (v) => setState(() => _onlyBlacklist = v),
            ),
            const SizedBox(width: 8),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: AppLang.tr('جميع الزبائن (${_customers.length})', 'Tous (${_customers.length})')),
              Tab(text: AppLang.tr('متابعة 30 يوماً (${_followUps.length})', 'Relance 30j (${_followUps.length})')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: AppLang.tr(
                        'ابحث بالاسم، الهاتف، أو الولاية...',
                        'Rechercher par nom, téléphone ou wilaya...',
                      ),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : filtered.isEmpty
                          ? Center(
                              child: Text(AppLang.tr(
                                'لا يوجد زبائن مطابقون.',
                                'Aucun client trouvé.',
                              )),
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.builder(
                                padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final c = filtered[index];
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    child: ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor: c.isBlacklisted
                                            ? Colors.red.shade100
                                            : (c.isVip
                                                ? Colors.amber.shade100
                                                : Colors.purple.shade50),
                                        child: Icon(
                                          c.isBlacklisted
                                              ? Icons.block
                                              : (c.isVip ? Icons.star : Icons.person),
                                          color: c.isBlacklisted
                                              ? Colors.red
                                              : (c.isVip
                                                  ? Colors.amber.shade800
                                                  : Theme.of(context).colorScheme.primary),
                                        ),
                                      ),
                                      title: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              c.customerName,
                                              style: const TextStyle(fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                          if (c.isVip && !c.isBlacklisted)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.amber.shade100,
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: const Text(
                                                'VIP',
                                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                        ],
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('${c.phone}  •  ${c.wilaya}'),
                                          const SizedBox(height: 3),
                                          Text(
                                            'الطلبات: ${c.totalOrders} | مسلّم: ${c.deliveredCount} | روتور: ${c.retourCount} | الإنفاق: ${c.totalSpent.toStringAsFixed(0)} دج',
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                        ],
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: 'WhatsApp',
                                            icon: const Icon(Icons.chat_outlined, color: Colors.green),
                                            onPressed: () => _openWhatsApp(c.phone),
                                          ),
                                          IconButton(
                                            tooltip: c.isBlacklisted
                                                ? AppLang.tr('إلغاء الحظر', 'Débloquer')
                                                : AppLang.tr('حظر الرقم', 'Bloquer'),
                                            icon: Icon(
                                              c.isBlacklisted ? Icons.check_circle_outline : Icons.block,
                                              color: c.isBlacklisted ? Colors.blue : Colors.red,
                                            ),
                                            onPressed: () async {
                                              await FbSalesDatabase.instance.toggleBlacklistPhone(c.phone);
                                              await _load();
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                ),
              ],
            ),
            _loading
                ? const Center(child: CircularProgressIndicator())
                : _followUps.isEmpty
                    ? Center(
                        child: Text(AppLang.tr(
                          'لا يوجد زبائن مرّ على تسليم طلبهم 25–90 يوماً.',
                          'Aucun client à relancer (25–90 jours).',
                        )),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _followUps.length,
                        itemBuilder: (context, index) {
                          final f = _followUps[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.teal.shade50,
                                child: Text('${f.daysSinceDelivery}d', style: TextStyle(color: Colors.teal.shade800, fontWeight: FontWeight.bold, fontSize: 12)),
                              ),
                              title: Text('${f.customerName} (${f.wilaya})', style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('آخر طلبية: ${f.lastItemsSummary}'),
                              trailing: FilledButton.tonalIcon(
                                icon: const Icon(Icons.chat, color: Colors.green, size: 18),
                                label: Text(AppLang.tr('تذكير', 'Relancer')),
                                onPressed: () => _openWhatsApp(
                                  f.phone,
                                  customText: 'مرحباً ${f.customerName} 🌸 من متجر LA BELLA By El Pedri، نتمنى أن منتجاتك (${f.lastItemsSummary}) نالت إعجابك! هل تودّين تجديد الطلبية؟ لدينا عروض جديدة لك.',
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ],
        ),
      ),
    );
  }
}
