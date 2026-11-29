import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_locale.dart';
import 'fb_sales_database.dart';

class SettingsBackupScreen extends StatefulWidget {
  const SettingsBackupScreen({super.key});

  @override
  State<SettingsBackupScreen> createState() => _SettingsBackupScreenState();
}

class _SettingsBackupScreenState extends State<SettingsBackupScreen> {
  bool _isBusy = false;
  String? _lastBackupAt;

  @override
  void initState() {
    super.initState();
    _loadLastBackup();
  }

  Future<void> _loadLastBackup() async {
    final ts = await FbSalesDatabase.instance.getSetting('last_backup_at');
    if (mounted) setState(() => _lastBackupAt = ts);
  }

  Future<String> _writeBackupFile(String filename, String content) async {
    await Clipboard.setData(ClipboardData(text: content));
    try {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (await downloadDir.exists()) {
        final f = File('${downloadDir.path}/$filename');
        await f.writeAsString(content);
        return f.path;
      }
    } catch (_) {}
    final tmpFile = File('${Directory.systemTemp.path}/$filename');
    await tmpFile.writeAsString(content);
    return tmpFile.path;
  }

  Future<void> _saveJsonBackup() async {
    setState(() => _isBusy = true);
    try {
      final jsonStr = await FbSalesDatabase.instance.exportDatabaseAsJson();
      final stamp = DateTime.now().toIso8601String().split('T').first;
      final path = await _writeBackupFile('la_bella_backup_$stamp.json', jsonStr);
      await FbSalesDatabase.instance.setSetting('last_backup_at', DateTime.now().toIso8601String());
      await _loadLastBackup();
      if (!mounted) return;
      _showMsg('تم حفظ الملف ($path) ونسخه إلى الحافظة أيضاً.');
    } catch (e) {
      if (!mounted) return;
      _showMsg('تعذر إنشاء النسخة الاحتياطية: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _saveCsvProducts() async {
    setState(() => _isBusy = true);
    try {
      final csvStr = await FbSalesDatabase.instance.exportProductsCsv();
      final stamp = DateTime.now().toIso8601String().split('T').first;
      final path = await _writeBackupFile('la_bella_products_$stamp.csv', csvStr);
      if (!mounted) return;
      _showMsg('تم حفظ قائمة المنتجات CSV ($path) ونسخها للحافظة.');
    } catch (e) {
      if (!mounted) return;
      _showMsg('تعذر تصدير المنتجات: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _saveCsvOrders() async {
    setState(() => _isBusy = true);
    try {
      final csvStr = await FbSalesDatabase.instance.exportOrdersCsv();
      final stamp = DateTime.now().toIso8601String().split('T').first;
      final path = await _writeBackupFile('la_bella_orders_$stamp.csv', csvStr);
      if (!mounted) return;
      _showMsg('تم حفظ جدول CSV ($path) ونسخه للحافظة.');
    } catch (e) {
      if (!mounted) return;
      _showMsg('تعذر تصدير CSV: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _restoreJsonBackupDialog() async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(AppLang.tr('استرجاع نسخة احتياطية (JSON)', 'Restaurer JSON')),
          content: TextField(
            controller: ctrl,
            maxLines: 6,
            decoration: InputDecoration(
              hintText: AppLang.tr(
                'الصق محتوى النسخة الاحتياطية JSON هنا...',
                'Collez le contenu JSON ici...',
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(AppLang.tr('إلغاء', 'Annuler')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(AppLang.tr('استرجاع البيانات', 'Restaurer')),
            ),
          ],
        );
      },
    );

    if (confirmed != true || ctrl.text.trim().isEmpty) return;

    setState(() => _isBusy = true);
    try {
      await FbSalesDatabase.instance.importDatabaseFromJson(ctrl.text.trim());
      if (!mounted) return;
      _showMsg('تم استرجاع جميع البيانات بنجاح.');
    } catch (e) {
      if (!mounted) return;
      _showMsg('صيغة النسخة الاحتياطية غير صالحة: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final lastText = _lastBackupAt == null
        ? AppLang.tr('لم يتم أخذ نسخة احتياطية بعد', 'Aucune sauvegarde récente')
        : _lastBackupAt!.split('T').first;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLang.tr('النسخ الاحتياطي والبيانات', 'Sauvegarde & Données')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.history, color: Colors.teal),
              title: Text(AppLang.tr('آخر نسخة احتياطية', 'Dernière sauvegarde')),
              subtitle: Text(lastText),
            ),
          ),
          const SizedBox(height: 10),
          if (_isBusy) const LinearProgressIndicator(),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.save_alt_outlined),
                  title: Text(AppLang.tr(
                    'حفظ نسخة احتياطية كملف (.json)',
                    'Enregistrer sauvegarde (.json)',
                  )),
                  subtitle: Text(AppLang.tr(
                    'يُحفظ في مجلد التنزيلات Download + الحافظة',
                    'Enregistré dans Download + Presse-papiers',
                  )),
                  onTap: _isBusy ? null : _saveJsonBackup,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_outlined),
                  title: Text(AppLang.tr(
                    'استرجاع نسخة احتياطية (JSON)',
                    'Restaurer sauvegarde (JSON)',
                  )),
                  subtitle: Text(AppLang.tr(
                    'استعادة البيانات من نسخة محفوظة',
                    'Restaurer depuis une sauvegarde JSON',
                  )),
                  onTap: _isBusy ? null : _restoreJsonBackupDialog,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.table_chart_outlined),
                  title: Text(AppLang.tr(
                    'تصدير الطلبيات كملف (.csv)',
                    'Exporter commandes (.csv)',
                  )),
                  subtitle: Text(AppLang.tr(
                    'لفتحها في Excel أو Google Sheets',
                    'Pour Excel ou Google Sheets',
                  )),
                  onTap: _isBusy ? null : _saveCsvOrders,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.inventory_outlined),
                  title: Text(AppLang.tr(
                    'تصدير قائمة المنتجات والأسعار (.csv)',
                    'Exporter produits & prix (.csv)',
                  )),
                  subtitle: Text(AppLang.tr(
                    'للمراجعة أو التعديل في Excel',
                    'Pour révision dans Excel',
                  )),
                  onTap: _isBusy ? null : _saveCsvProducts,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
