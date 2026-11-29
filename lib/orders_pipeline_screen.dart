import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_locale.dart';
import 'barcode_scanner_screen.dart';
import 'barcode_scanner_screen.dart';
import 'bon_livraison_pdf.dart';
import 'more_features_screen.dart';
import 'courier_api_service.dart';
import 'fb_sales_database.dart';
import 'fb_sales_models.dart';
import 'general_settings_screen.dart';
import 'proforma_invoice_screen.dart';
import 'quick_order_screen.dart';

enum OrdersDateFilter {
  all('الكل'),
  today('اليوم'),
  thisWeek('هذا الأسبوع'),
  custom('فترة مخصصة');

  final String label;
  const OrdersDateFilter(this.label);
}

class OrdersPipelineScreen extends StatefulWidget {
  final VoidCallback? onOrdersChanged;
  const OrdersPipelineScreen({super.key, this.onOrdersChanged});

  @override
  State<OrdersPipelineScreen> createState() => _OrdersPipelineScreenState();
}

class _OrdersPipelineScreenState extends State<OrdersPipelineScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<SalesOrder> _allOrders = [];
  String _searchQuery = '';
  OrdersDateFilter _dateFilter = OrdersDateFilter.all;
  DateTimeRange? _customRange;
  bool _selectionMode = false;
  bool _showFilters = true;
  Map<String, dynamic> _todaySummary = {'todayOrders': 0, 'todaySales': 0.0, 'pendingOrders': 0};
  final Set<int> _selectedIds = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    setState(() => _isLoading = true);
    final list = await FbSalesDatabase.instance.getOrders();
    final todaySum = await FbSalesDatabase.instance.getTodayQuickSummary();
    if (!mounted) return;
    setState(() {
      _allOrders = list;
      _isLoading = false;
    });
    widget.onOrdersChanged?.call();
  }

  List<SalesOrder> get _filteredOrders {
    final now = DateTime.now();
    return _allOrders.where((o) {
      if (_dateFilter == OrdersDateFilter.today) {
        final sameDay = o.createdAt.year == now.year &&
            o.createdAt.month == now.month &&
            o.createdAt.day == now.day;
        if (!sameDay) return false;
      } else if (_dateFilter == OrdersDateFilter.custom && _customRange != null) {
      final start = _customRange!.start;
      final end = _customRange!.end.add(const Duration(hours: 23, minutes: 59, seconds: 59));
      list = list.where((o) => !o.createdAt.isBefore(start) && !o.createdAt.isAfter(end)).toList();
    } else if (_dateFilter == OrdersDateFilter.thisWeek) {
        if (now.difference(o.createdAt).inDays > 7) return false;
      }

      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.trim().toLowerCase();
      return o.customerName.toLowerCase().contains(q) ||
          o.phone.toLowerCase().contains(q) ||
          o.wilaya.toLowerCase().contains(q) ||
          o.trackingCode.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _callCustomer(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone.trim());
    if (!await launchUrl(uri)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح تطبيق الاتصال')),
      );
    }
  }

  Future<void> _openWhatsApp(SalesOrder order) async {
    var digits = order.phone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0')) {
      digits = '213${digits.substring(1)}';
    }
    final trackPart = order.trackingCode.isNotEmpty
        ? ' رقم التتبع: ${order.trackingCode}.'
        : '';
    final store = await FbSalesDatabase.instance.getStoreSettings();
    final tpl = (await FbSalesDatabase.instance.getSetting('whatsapp_template')) ??
        'السلام عليكم {name}، بخصوص طلبيتك من {store} ({total} دج).';
    final filled = tpl
        .replaceAll('{name}', order.customerName)
        .replaceAll('{store}', store['store_name'] ?? 'LA BELLA')
        .replaceAll('{total}', order.totalAmount.toStringAsFixed(0));
    final msg = Uri.encodeComponent('$filled$trackPart');
    final uri = Uri.parse('https://wa.me/$digits?text=$msg');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح واتساب')),
      );
    }
  }

  void _copyForCourier(SalesOrder order) {
    final itemsStr = order.items
        .map((i) => '${i.productName ?? 'منتج'} × ${i.quantity}')
        .join(' + ');
    final summary =
        '${order.customerName} | ${order.phone} | ${order.wilaya} | $itemsStr | ${order.totalAmount.toStringAsFixed(0)} دج';
    Clipboard.setData(ClipboardData(text: summary));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ ملخص الطلبية لشركة التوصيل')),
    );
  }

  Future<void> _changeStatus(SalesOrder order, OrderStatus nextStatus) async {
    double? retourCost;
    String? trackingCode;

    if (nextStatus == OrderStatus.retour) {
      retourCost = await _askRetourCostDialog();
      if (retourCost == null) return;
    } else if (nextStatus == OrderStatus.shipped) {
      trackingCode = await _askTrackingDialog();
    }

    try {
      await FbSalesDatabase.instance.updateOrderStatus(
        orderId: order.id!,
        newStatus: nextStatus,
        retourCost: retourCost,
        trackingCode: trackingCode,
      );
      HapticFeedback.mediumImpact();
      await _loadOrders();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تحويل الطلبية إلى: ${nextStatus.labelAr}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تغيير الحالة: $e')),
      );
    }
  }

  Future<String?> _askTrackingDialog() async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('رقم التتبع / البوردرو (اختياري)'),
          content: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: ctrl,
                  decoration: const InputDecoration(
                    labelText: 'رقم التتبع (Tracking)',
                    hintText: 'مثلاً YAL-12345',
                  ),
                ),
              ),
              IconButton(
                onPressed: () async {
                  final code = await Navigator.push<String>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const BarcodeScannerScreen(
                        title: 'مسح باركود البوردرو',
                      ),
                    ),
                  );
                  if (code != null) ctrl.text = code;
                },
                icon: const Icon(Icons.qr_code_scanner),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, ''),
              child: const Text('تخطي'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, ctrl.text.trim()),
              child: const Text('حفظ وإرسال'),
            ),
          ],
        ),
      ),
    );
  }

  Future<double?> _askRetourCostDialog() async {
    final defRetour = (await FbSalesDatabase.instance.getSetting('default_retour_cost')) ?? '0';
    if (!mounted) return null;
    final controller = TextEditingController(text: defRetour.isEmpty ? '0' : defRetour);
    return showDialog<double>(
      context: context,
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تسجيل تكلفة الروتور'),
            content: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'تكلفة الروتور التي تتحملها (دج)',
                hintText: 'مثلاً 300 أو 0',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  final value = double.tryParse(controller.text.trim()) ?? 0;
                  Navigator.pop(context, value);
                },
                child: const Text('تأكيد الروتور'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _sendViaYalidineApi(SalesOrder order) async {
    try {
      final tracking = await CourierApiService.sendOrderToYalidine(order);
      await FbSalesDatabase.instance.updateOrderStatus(
        orderId: order.id!,
        newStatus: OrderStatus.shipped,
        trackingCode: tracking,
      );
      await _loadOrders();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم الإرسال عبر Yalidine! التتبع: $tracking')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Future<void> _printOrderPdf(SalesOrder order) async {
    try {
      await BonLivraisonPdfService.printOrShareOrder(order);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر توليد وصل التسليم: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const tabs = OrderStatus.values;
    final currentOrders = _filteredOrders;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTabController(
        length: tabs.length,
        child: Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                ClipOval(
                  child: Image.asset(
                    'assets/logo.jpg',
                    width: 30,
                    height: 30,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                Text(AppLang.tr('الطلبيات', 'Commandes')),
              ],
            ),
            actions: [

              IconButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ProformaInvoiceScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.receipt_long_outlined),
                tooltip: 'فاتورة شكلية (بلا مخزون)',
              ),
              IconButton(
                onPressed: () => setState(() => _showFilters = !_showFilters),
                icon: Icon(_showFilters ? Icons.filter_list_off : Icons.filter_list),
                tooltip: 'إظهار/إخفاء البحث والفلاتر',
              ),
              IconButton(
                onPressed: _syncYalidineStatuses,
                icon: const Icon(Icons.sync),
                tooltip: 'مزامنة حالات Yalidine أونلاين',
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _selectionMode = !_selectionMode;
                    if (!_selectionMode) _selectedIds.clear();
                  });
                },
                icon: Icon(_selectionMode ? Icons.close : Icons.checklist_rtl),
                tooltip: _selectionMode ? 'إلغاء التحديد' : 'تحديد متعدد (تحديث/طباعة)',
              ),
              IconButton(
                onPressed: _loadOrders,
                icon: const Icon(Icons.refresh),
                tooltip: AppLang.tr('تحديث', 'Actualiser'),
              ),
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
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(140),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: InputDecoration(
                        hintText: 'بحث بالاسم، الهاتف، الولاية، أو التتبع...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        isDense: true,
                      ),
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: OrdersDateFilter.values.map((f) {
                        return Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ChoiceChip(
                            label: Text(f.label, style: const TextStyle(fontSize: 12)),
                            selected: _dateFilter == f,
                            onSelected: (_) async {
                              if (f == OrdersDateFilter.custom) {
                                final picked = await showDateRangePicker(
                                  context: context,
                                  firstDate: DateTime(2023),
                                  lastDate: DateTime.now().add(const Duration(days: 1)),
                                  initialDateRange: _customRange,
                                );
                                if (picked == null) return;
                                setState(() {
                                  _customRange = picked;
                                  _dateFilter = f;
                                });
                              } else {
                                setState(() => _dateFilter = f);
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  TabBar(
                    isScrollable: true,
                    tabs: tabs.map((status) {
                      final count =
                          currentOrders.where((o) => o.status == status).length;
                      return Tab(text: '${status.labelAr} ($count)');
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          persistentFooterButtons: _selectionMode && _selectedIds.isNotEmpty
              ? [
                  FilledButton.icon(
                    onPressed: () => _bulkChangeStatus(OrderStatus.shipped),
                    icon: const Icon(Icons.local_shipping, size: 18),
                    label: Text('شحن (${_selectedIds.length})'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _bulkChangeStatus(OrderStatus.delivered),
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: Text('تسليم (${_selectedIds.length})'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _printSelectedBatch,
                    icon: const Icon(Icons.print, size: 18),
                    label: const Text('طباعة'),
                  ),
                ]
              : null,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final created = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const QuickOrderScreen()),
              );
              if (created == true) {
                _loadOrders();
              }
            },
            icon: const Icon(Icons.add),
            label: const Text('طلبية جديدة'),
          ),
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      color: const Color(0xFF5A1846).withValues(alpha: 0.06),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Text('طلبيات اليوم: ${_todaySummary['todayOrders']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              Text('قيد التأكيد: ${_todaySummary['pendingOrders']}', style: const TextStyle(fontSize: 12, color: Colors.orange, fontWeight: FontWeight.bold)),
                              Text('مبيعات اليوم: ${(_todaySummary['todaySales'] as num).toStringAsFixed(0)} دج', style: const TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.tonalIcon(
                                  onPressed: () => _openQuickOrder(),
                                  icon: const Icon(Icons.add_shopping_cart, size: 16),
                                  label: const Text('طلب فيسبوك', style: TextStyle(fontSize: 11.5)),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: FilledButton.tonalIcon(
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => const DirectPosScreen()),
                                  ),
                                  icon: const Icon(Icons.point_of_sale, size: 16),
                                  label: const Text('كاشير المحل', style: TextStyle(fontSize: 11.5)),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _openPriceChecker,
                                  icon: const Icon(Icons.qr_code_scanner, size: 16),
                                  label: const Text('فحص السعر', style: TextStyle(fontSize: 11.5)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                  children: tabs.map((status) {
                    final filtered =
                        currentOrders.where((o) => o.status == status).toList();
                    if (filtered.isEmpty) {
                      return Center(
                        child: Text('لا توجد طلبيات في حالة "${status.labelAr}"'),
                      );
                    }
                    return RefreshIndicator(
                      onRefresh: _loadOrders,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) =>
                            _buildOrderCard(filtered[index]),
                      ),
                    );
                  }).toList(),
                ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildOrderCard(SalesOrder order) {
    final itemsText = order.items
        .map((i) => '${i.productName ?? 'منتج #${i.productId}'} × ${i.quantity}')
        .join('، ');

    final canEdit = order.status == OrderStatus.pending ||
        order.status == OrderStatus.confirmed;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: order.isPendingOver24h
            ? const BorderSide(color: Colors.orange, width: 1.5)
            : const BorderSide(color: Color(0xFFEAD2D8)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (order.isPendingOver24h) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'تنبيه: معلّقة أكثر من 24 ساعة',
                  style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.deepOrange,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: if (_selectionMode && order.id != null)
                  Checkbox(
                    value: _selectedIds.contains(order.id!),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selectedIds.add(order.id!);
                        } else {
                          _selectedIds.remove(order.id!);
                        }
                      });
                    },
                  ),
                Text(
                    '${order.customerName} — ${order.wilaya}',
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${order.totalAmount.toStringAsFixed(0)} دج',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(order.phone, style: const TextStyle(color: Colors.grey)),
                const Spacer(),
                Text(
                  order.deliveryType == DeliveryType.local
                      ? 'توصيل محلي'
                      : 'توصيل: ${order.courierName.isEmpty ? 'شركة' : order.courierName}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
            if (order.trackingCode.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'رقم التتبع: ${order.trackingCode}',
                style: const TextStyle(
                    fontSize: 12,
                    color: Colors.indigo,
                    fontWeight: FontWeight.w600),
              ),
            ],
            if (itemsText.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(itemsText, style: const TextStyle(fontSize: 13)),
            ],
            if (order.status == OrderStatus.retour && order.retourCost > 0) ...[
              const SizedBox(height: 4),
              Text(
                'تكلفة الروتور: ${order.retourCost.toStringAsFixed(0)} دج',
                style: const TextStyle(fontSize: 12, color: Colors.red),
              ),
            ],
            const SizedBox(height: 10),
            // Clean colored icon toolbar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _iconAction(
                  icon: Icons.call,
                  color: Colors.blue,
                  tooltip: 'اتصال',
                  onTap: () => _callCustomer(order.phone),
                ),
                _iconAction(
                  icon: Icons.chat,
                  color: Colors.green,
                  tooltip: 'واتساب',
                  onTap: () => _openWhatsApp(order),
                ),
                _iconAction(
                  icon: Icons.local_shipping_outlined,
                  color: Colors.indigo,
                  tooltip: 'نسخ لشركة التوصيل',
                  onTap: () => _copyForCourier(order),
                ),
                if (canEdit)
                  _iconAction(
                    icon: Icons.edit_outlined,
                    color: Colors.orange,
                    tooltip: 'تعديل الطلبية',
                    onTap: () async {
                      final updated = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => QuickOrderScreen(existingOrder: order),
                        ),
                      );
                      if (updated == true) _loadOrders();
                    },
                  ),
                _iconAction(
                  icon: Icons.picture_as_pdf_outlined,
                  color: const Color(0xFF5A1846),
                  tooltip: 'وصل PDF',
                  onTap: () => _printOrderPdf(order),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildActionButtons(order),
          ],
        ),
      ),
    );
  }

  Widget _iconAction({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: CircleAvatar(
          radius: 18,
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );
  }

  Widget _buildActionButtons(SalesOrder order) {
    switch (order.status) {
      case OrderStatus.pending:
        return Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => _changeStatus(order, OrderStatus.confirmed),
                child: const Text('تأكيد الطلبية'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: () => _changeStatus(order, OrderStatus.retour),
              child: const Text('إلغاء'),
            ),
          ],
        );
      case OrderStatus.confirmed:
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _changeStatus(order, OrderStatus.shipped),
                    icon: const Icon(Icons.local_shipping_outlined),
                    label: const Text('إرسال للتوصيل'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => _changeStatus(order, OrderStatus.delivered),
                  child: const Text('تم التسليم'),
                ),
              ],
            ),
            if (order.deliveryType == DeliveryType.courier) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () => _sendViaYalidineApi(order),
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('إرسال تلقائي عبر Yalidine API'),
                ),
              ),
            ],
          ],
        );
      case OrderStatus.shipped:
        return Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _changeStatus(order, OrderStatus.delivered),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('مسلّمة'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _changeStatus(order, OrderStatus.retour),
                icon: const Icon(Icons.assignment_return_outlined, color: Colors.red),
                label: const Text('روتور', style: TextStyle(color: Colors.red)),
              ),
            ),
          ],
        );
      case OrderStatus.delivered:
        return Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            if (order.deliveryType == DeliveryType.courier)
              FilterChip(
                selected: order.isCodCollected,
                avatar: Icon(
                  order.isCodCollected ? Icons.check_circle : Icons.hourglass_empty,
                  size: 16,
                  color: order.isCodCollected ? Colors.green : Colors.orange,
                ),
                label: Text(
                  order.isCodCollected ? 'تم تحصيل COD' : 'تأكيد تحصيل COD',
                  style: const TextStyle(fontSize: 12),
                ),
                onSelected: (v) async {
                  if (order.id == null) return;
                  await FbSalesDatabase.instance.toggleCodCollected(order.id!, v);
                  await _loadOrders();
                },
              ),
            OutlinedButton.icon(
              onPressed: () => _showPartialReturnDialog(order),
              icon: const Icon(Icons.undo, size: 16, color: Colors.deepOrange),
              label: const Text('رجوع جزئي', style: TextStyle(color: Colors.deepOrange, fontSize: 12)),
            ),
          ],
        );
      case OrderStatus.retour:
        return const SizedBox.shrink();
    }
  }

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _syncYalidineStatuses() async {
    try {
      final count = await CourierApiService.syncYalidineStatuses();
      await _loadOrders();
      widget.onOrdersChanged?.call();
      if (!mounted) return;
      _showMsg(count > 0
          ? 'تم تحديث حالة $count طلبية تلقائياً من Yalidine.'
          : 'لا توجد تحديثات جديدة من Yalidine حالياً.');
    } catch (e) {
      if (!mounted) return;
      _showMsg(e.toString());
    }
  }

  Future<void> _bulkChangeStatus(OrderStatus target) async {
    final ids = _selectedIds.toList();
    final updated = await FbSalesDatabase.instance.bulkUpdateOrderStatus(
      orderIds: ids,
      newStatus: target,
    );
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
    await _loadOrders();
    widget.onOrdersChanged?.call();
    if (!mounted) return;
    _showMsg('تم تحديث حالة $updated طلبيات.');
  }

  Future<void> _printSelectedBatch() async {
    final selected = _orders.where((o) => o.id != null && _selectedIds.contains(o.id!)).toList();
    if (selected.isEmpty) return;
    await BonLivraisonPdfService.printOrShareBatch(selected);
  }

  Future<void> _showPartialReturnDialog(SalesOrder order) async {
    if (order.id == null || order.items.isEmpty) return;
    final Map<int, int> returnQtys = {
      for (final item in order.items)
        if (item.id != null) item.id!: 0,
    };
    final costCtrl = TextEditingController(text: '0');

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setD) => AlertDialog(
          title: Text('رجوع جزئي — طلبية #${order.id}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...order.items.where((i) => i.id != null).map((item) {
                  final cur = returnQtys[item.id!] ?? 0;
                  return Row(
                    children: [
                      Expanded(child: Text('${item.productName ?? 'منتج'} (×${item.quantity})')),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: cur > 0 ? () => setD(() => returnQtys[item.id!] = cur - 1) : null,
                      ),
                      Text('$cur', style: const TextStyle(fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: cur < item.quantity ? () => setD(() => returnQtys[item.id!] = cur + 1) : null,
                      ),
                    ],
                  );
                }),
                const SizedBox(height: 8),
                TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'رسوم إضافية للرجوع (دج)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('تأكيد الرجوع')),
          ],
        ),
      ),
    );

    if (ok != true) return;
    await FbSalesDatabase.instance.partialReturnOrder(
      orderId: order.id!,
      returnedItemQtys: returnQtys,
      extraRetourCost: double.tryParse(costCtrl.text.trim()) ?? 0,
    );
    await _loadOrders();
    widget.onOrdersChanged?.call();
    if (!mounted) return;
    _showMsg('تم تسجيل الرجوع الجزئي وإعادة القطع للمخزون.');
  }


  Future<void> _openPriceChecker() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (code == null || code.trim().isEmpty || !mounted) return;
    final prod = await FbSalesDatabase.instance.getProductByBarcode(code.trim());
    if (!mounted) return;
    if (prod == null) {
      _showMsg('لم يتم العثور على منتج بالباركود: $code');
      return;
    }
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(prod.displayName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('سعر البيع: ${prod.sellPrice.toStringAsFixed(0)} دج',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green)),
            if (prod.wholesalePrice > 0)
              Text('سعر الجملة (${prod.wholesaleMinQty}+): ${prod.wholesalePrice.toStringAsFixed(0)} دج'),
            const SizedBox(height: 6),
            Text('المتوفر في المخزون: ${prod.stockAvailable} قطعة'),
          ],
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('حسناً')),
        ],
      ),
    );
  }

}
