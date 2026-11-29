import 'package:flutter/material.dart';
import 'app_locale.dart';
import 'fb_sales_database.dart';
import 'fb_sales_models.dart';
import 'monthly_report_pdf.dart';

enum ProfitPeriod {
  today('اليوم'),
  last7Days('آخر 7 أيام'),
  thisMonth('هذا الشهر'),
  allTime('الكل'),
  custom('فترة مخصصة');

  final String label;
  const ProfitPeriod(this.label);
}

class NetProfitScreen extends StatefulWidget {
  const NetProfitScreen({super.key});

  @override
  State<NetProfitScreen> createState() => _NetProfitScreenState();
}

class _NetProfitScreenState extends State<NetProfitScreen> {
  ProfitPeriod _selectedPeriod = ProfitPeriod.thisMonth;
  DateTimeRange? _customRange;
  ProfitSummary? _summary;
  List<WilayaStat> _wilayaStats = [];
  List<ProductPerformanceStat> _productStats = [];
  bool _isLoading = true;
  bool _isLocked = false;
  String? _savedPin;
  final _pinInputCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  @override
  void dispose() {
    _pinInputCtrl.dispose();
    super.dispose();
  }

  DateTime? _periodStart(ProfitPeriod period) {
    final now = DateTime.now();
    switch (period) {
      case ProfitPeriod.today:
        return DateTime(now.year, now.month, now.day);
      case ProfitPeriod.last7Days:
        return now.subtract(const Duration(days: 7));
      case ProfitPeriod.thisMonth:
        return DateTime(now.year, now.month, 1);
      case ProfitPeriod.allTime:
        return null;
      case ProfitPeriod.custom:
        return _customRange?.start;
    }
  }

  Future<void> _loadSummary() async {
    setState(() => _isLoading = true);
    final pin = await FbSalesDatabase.instance.getPinCode();
    final fromDate = _periodStart(_selectedPeriod);
    final toDate = _selectedPeriod == ProfitPeriod.custom && _customRange != null
        ? _customRange!.end.add(const Duration(hours: 23, minutes: 59, seconds: 59))
        : null;
    final summary =
        await FbSalesDatabase.instance.getNetProfitSummary(from: fromDate, to: toDate);
    final wilayas =
        await FbSalesDatabase.instance.getWilayaStats(from: fromDate, to: toDate);
    final prodStats =
        await FbSalesDatabase.instance.getProductPerformanceStats(from: fromDate, to: toDate);

    if (!mounted) return;
    setState(() {
      _savedPin = pin;
      if (pin != null && _pinInputCtrl.text.trim() != pin) {
        _isLocked = true;
      } else {
        _isLocked = false;
      }
      _summary = summary;
      _wilayaStats = wilayas;
      _productStats = prodStats;
      _isLoading = false;
    });
  }

  Future<void> _openAddExpenseDialog() async {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String category = 'ads';
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: const Text('تسجيل مصروف جديد'),
                content: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<String>(
                        value: category,
                        decoration: const InputDecoration(labelText: 'النوع'),
                        items: const [
                          DropdownMenuItem(
                            value: 'ads',
                            child: Text('إعلان فيسبوك (Sponsoring)'),
                          ),
                          DropdownMenuItem(
                            value: 'packaging',
                            child: Text('تغليف ومستلزمات'),
                          ),
                          DropdownMenuItem(
                            value: 'other',
                            child: Text('مصاريف أخرى'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setDialogState(() => category = v);
                        },
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: ['إعلان فيسبوك', 'تغليف وساشيات', 'كراء / كهرباء', 'نقل'].map((preset) {
                          return ActionChip(
                            label: Text(preset, style: const TextStyle(fontSize: 11.5)),
                            onPressed: () => titleCtrl.text = preset,
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(
                          labelText: 'الوصف (مثلاً: حملة فيسبوك)',
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'مطلوب' : null,
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: amountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'المبلغ (دج)',
                        ),
                        validator: (v) =>
                            double.tryParse(v?.trim() ?? '') == null
                                ? 'أدخل مبلغاً صحيحاً'
                                : null,
                      ),
                    ],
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
                      await FbSalesDatabase.instance.insertExpense(
                        Expense(
                          title: titleCtrl.text.trim(),
                          category: category,
                          amount: double.parse(amountCtrl.text.trim()),
                          date: DateTime.now(),
                        ),
                      );
                      if (context.mounted) Navigator.pop(context, true);
                    },
                    child: const Text('حفظ المصروف'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (saved == true) {
      _loadSummary();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLoading && _isLocked) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('الأرباح محمية')),
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline, size: 64),
                const SizedBox(height: 12),
                const Text(
                  'أدخل الرمز السري (PIN) لعرض الأرباح الصافية',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _pinInputCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(
                    hintText: '****',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {
                    if (_pinInputCtrl.text.trim() == _savedPin) {
                      setState(() => _isLocked = false);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('الرمز السري غير صحيح')),
                      );
                    }
                  },
                  child: const Text('فتح'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الفائدة الصافية والمصاريف'),
          actions: [
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              tooltip: 'تصدير التقرير الشهري PDF',
              onPressed: _summary == null
                  ? null
                  : () => MonthlyReportPdf.shareMonthlyReport(
                        summary: _summary!,
                        wilayas: _wilayaStats,
                        products: _productStats,
                        periodLabel: _selectedPeriod.label,
                      ),
            ),
          ],
          actions: [
            IconButton(
              onPressed: _loadSummary,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _openAddExpenseDialog,
          icon: const Icon(Icons.add),
          label: const Text('تسجيل مصروف'),
        ),
        body: _isLoading || _summary == null
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadSummary,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ProfitPeriod.values.map((period) {
                          return Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: ChoiceChip(
                              label: Text(period.label),
                              selected: _selectedPeriod == period,
                              onSelected: (_) async {
                                if (period == ProfitPeriod.custom) {
                                  final picked = await showDateRangePicker(
                                    context: context,
                                    firstDate: DateTime(2023),
                                    lastDate: DateTime.now().add(const Duration(days: 1)),
                                    initialDateRange: _customRange,
                                  );
                                  if (picked == null) return;
                                  setState(() {
                                    _customRange = picked;
                                    _selectedPeriod = period;
                                  });
                                } else {
                                  setState(() => _selectedPeriod = period);
                                }
                                _loadSummary();
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildNetProfitHeroCard(_summary!),
                    const SizedBox(height: 12),
                    _buildMetricTile(
                      title: 'مبيعات الطلبيات المسلّمة (${_summary!.deliveredCount})',
                      value: '${_summary!.deliveredSales.toStringAsFixed(0)} دج',
                      icon: Icons.payments_outlined,
                      color: Colors.blue,
                    ),
                    _buildMetricTile(
                      title: 'الكاش المحصّل فعلياً (محلي + مستلم من التوصيل)',
                      value: '${_summary!.collectedCash.toStringAsFixed(0)} دج',
                      icon: Icons.account_balance_wallet_outlined,
                      color: Colors.green,
                    ),
                    _buildMetricTile(
                      title: 'مبلغ معلق عند شركات التوصيل (COD لم يُحصّل)',
                      value: '${_summary!.pendingCodCash.toStringAsFixed(0)} دج',
                      icon: Icons.hourglass_top_outlined,
                      color: Colors.amber.shade800,
                    ),
                    _buildMetricTile(
                      title: 'تكلفة شراء السلع المسلّمة',
                      value: '- ${_summary!.deliveredGoodsCost.toStringAsFixed(0)} دج',
                      icon: Icons.inventory_2_outlined,
                      color: Colors.orange,
                    ),
                    _buildMetricTile(
                      title: 'خسائر الروتور (${_summary!.retourCount} طلبيات)',
                      value: '- ${_summary!.totalRetourCost.toStringAsFixed(0)} دج',
                      icon: Icons.assignment_return_outlined,
                      color: Colors.red,
                    ),
                    _buildMetricTile(
                      title: 'مصاريف الإعلانات والتغليف',
                      value: '- ${_summary!.totalExpenses.toStringAsFixed(0)} دج',
                      icon: Icons.campaign_outlined,
                      color: Colors.purple,
                    ),
                    _buildMetricTile(
                      title: 'نسبة الروتور الإجمالية',
                      value: '${_summary!.retourRatePercent.toStringAsFixed(1)} %',
                      icon: Icons.percent,
                      color: Colors.teal,
                    ),
                    if (_productStats.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text(
                        'أرباح المنتجات ونسبة المرتجعات',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      ..._productStats.take(8).map((p) => Card(
                            margin: const EdgeInsets.only(bottom: 6),
                            child: ListTile(
                              title: Text(
                                p.productName,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                'مباع: ${p.soldQty} | روتور: ${p.retourQty}',
                              ),
                              trailing: Text(
                                '${p.profit.toStringAsFixed(0)} دج',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                            ),
                          )),
                    ],
                    if (_wilayaStats.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text(
                        'أداء الولايات ونسبة الروتور',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._wilayaStats.take(8).map((w) => Card(
                            margin: const EdgeInsets.only(bottom: 6),
                            child: ListTile(
                              title: Text(
                                w.wilaya,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                'الكل: ${w.totalOrders} | مسلّم: ${w.deliveredCount} | روتور: ${w.retourCount}',
                              ),
                              trailing: Text(
                                '${w.retourRatePercent.toStringAsFixed(0)}%',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: w.retourRatePercent >= 30
                                      ? Colors.red
                                      : Colors.green,
                                ),
                              ),
                            ),
                          )),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildNetProfitHeroCard(ProfitSummary summary) {
    final isPositive = summary.netProfit >= 0;
    return Card(
      color: isPositive ? Colors.green.shade50 : Colors.red.shade50,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text(
              'الفائدة الصافية الحقيقية',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              '${summary.netProfit.toStringAsFixed(0)} دج',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
                color: isPositive ? Colors.green.shade800 : Colors.red.shade800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTile({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color),
        ),
        title: Text(title),
        trailing: Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
      ),
    );
  }
}
