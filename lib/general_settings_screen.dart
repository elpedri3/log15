import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'app_locale.dart';
import 'fb_sales_database.dart';
import 'more_features_screen.dart';
import 'wilayas_data.dart';

class GeneralSettingsScreen extends StatefulWidget {
  const GeneralSettingsScreen({super.key});

  @override
  State<GeneralSettingsScreen> createState() => _GeneralSettingsScreenState();
}

class _GeneralSettingsScreenState extends State<GeneralSettingsScreen> {
  final _storeNameCtrl = TextEditingController();
  final _subTitleCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _fbPageCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _pdfFooterCtrl = TextEditingController();
  final _freeDeliveryCtrl = TextEditingController();
  final _defaultRetourCtrl = TextEditingController();
  final _whatsappTemplateCtrl = TextEditingController();
  final _yalidineIdCtrl = TextEditingController();
  final _yalidineTokenCtrl = TextEditingController();

  String? _logoPath;
  String _defaultCourier = algerianCouriers.first;
  String _paperSize = 'A4';
  int _startTab = 0;
  bool _isLoading = true;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _subTitleCtrl.dispose();
    _phoneCtrl.dispose();
    _fbPageCtrl.dispose();
    _addressCtrl.dispose();
    _pdfFooterCtrl.dispose();
    _freeDeliveryCtrl.dispose();
    _defaultRetourCtrl.dispose();
    _whatsappTemplateCtrl.dispose();
    _yalidineIdCtrl.dispose();
    _yalidineTokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    final s = await FbSalesDatabase.instance.getStoreSettings();
    final db = FbSalesDatabase.instance;
    final paper = (await db.getSetting('paper_size')) ?? 'A4';
    final courier = (await db.getSetting('default_courier')) ?? algerianCouriers.first;
    final freeMin = (await db.getSetting('free_delivery_min')) ?? '0';
    final defRetour = (await db.getSetting('default_retour_cost')) ?? '0';
    final waTpl = (await db.getSetting('whatsapp_template')) ??
        'السلام عليكم {name}، بخصوص طلبيتك من {store} ({total} دج).';
    final startTab = int.tryParse((await db.getSetting('start_tab')) ?? '0') ?? 0;
    _yalidineIdCtrl.text = (await db.getSetting('yalidine_api_id')) ?? '';
    _yalidineTokenCtrl.text = (await db.getSetting('yalidine_api_token')) ?? '';

    if (!mounted) return;
    _storeNameCtrl.text = s['store_name']!;
    _subTitleCtrl.text = s['store_subtitle']!;
    _phoneCtrl.text = s['store_phone']!;
    _fbPageCtrl.text = s['store_facebook']!;
    _addressCtrl.text = s['store_address']!;
    _pdfFooterCtrl.text = s['pdf_footer_note'] ?? '';
    _logoPath = s['store_logo_path'];
    _freeDeliveryCtrl.text = freeMin;
    _defaultRetourCtrl.text = defRetour;
    _whatsappTemplateCtrl.text = waTpl;
    _paperSize = paper;
    _defaultCourier = algerianCouriers.contains(courier)
        ? courier
        : algerianCouriers.first;
    _startTab = startTab.clamp(0, 3);
    setState(() => _isLoading = false);
  }

  Future<void> _pickLogoFromGallery() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, maxWidth: 600);
    if (file == null || !mounted) return;
    setState(() => _logoPath = file.path);
    await FbSalesDatabase.instance.setSetting('store_logo_path', file.path);
    _showMsg(AppLang.tr('تم تحديث الشعار بنجاح.', 'Logo mis à jour.'));
  }

  Future<void> _saveAllSettings() async {
    setState(() => _isBusy = true);
    final db = FbSalesDatabase.instance;
    await db.saveStoreSettings(
      storeName: _storeNameCtrl.text.trim(),
      subtitle: _subTitleCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      facebook: _fbPageCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      pdfFooter: _pdfFooterCtrl.text.trim(),
      logoPath: _logoPath,
    );
    await db.setSetting('default_courier', _defaultCourier);
    await db.setSetting('paper_size', _paperSize);
    await db.setSetting('free_delivery_min', _freeDeliveryCtrl.text.trim());
    await db.setSetting('default_retour_cost', _defaultRetourCtrl.text.trim());
    await db.setSetting('whatsapp_template', _whatsappTemplateCtrl.text.trim());
    await db.setSetting('start_tab', '$_startTab');
    await db.setSetting('yalidine_api_id', _yalidineIdCtrl.text.trim());
    await db.setSetting('yalidine_api_token', _yalidineTokenCtrl.text.trim());

    if (!mounted) return;
    setState(() => _isBusy = false);
    _showMsg(AppLang.tr('تم حفظ جميع الإعدادات بنجاح.', 'Tous les paramètres enregistrés.'));
  }

  Future<void> _configurePinDialog() async {
    final currentPin = await FbSalesDatabase.instance.getPinCode();
    if (!mounted) return;
    final ctrl = TextEditingController(text: currentPin ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLang.tr('قفل الأرباح برمز سري (PIN)', 'Code PIN bénéfices')),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: AppLang.tr(
              'أدخل الرمز السري (اتركه فارغاً لإلغاء القفل)',
              'Entrez le code PIN (laisser vide pour désactiver)',
            ),
            hintText: '1234',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLang.tr('إلغاء', 'Annuler')),
          ),
          FilledButton(
            onPressed: () async {
              await FbSalesDatabase.instance.setPinCode(ctrl.text.trim());
              if (context.mounted) Navigator.pop(context, true);
            },
            child: Text(AppLang.tr('حفظ', 'Enregistrer')),
          ),
        ],
      ),
    );
    if (saved == true) {
      _showMsg(
        ctrl.text.trim().isEmpty
            ? AppLang.tr('تم إلغاء قفل الأرباح.', 'Code PIN désactivé.')
            : AppLang.tr('تم تفعيل قفل الأرباح.', 'Code PIN activé.'),
      );
    }
  }

  Future<void> _copyJsonBackup() async {
    setState(() => _isBusy = true);
    try {
      final jsonStr = await FbSalesDatabase.instance.exportDatabaseAsJson();
      await Clipboard.setData(ClipboardData(text: jsonStr));
      if (!mounted) return;
      _showMsg(AppLang.tr('تم نسخ النسخة الاحتياطية (JSON) إلى الحافظة.', 'Sauvegarde JSON copiée.'));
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
      _showMsg(AppLang.tr('تم نسخ جدول الطلبيات (CSV) إلى الحافظة.', 'Export CSV copié.'));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _restoreJsonBackupDialog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLang.tr('استرجاع نسخة احتياطية (JSON)', 'Restaurer JSON')),
        content: TextField(
          controller: ctrl,
          maxLines: 5,
          decoration: InputDecoration(
            hintText: AppLang.tr('الصق محتوى JSON هنا...', 'Collez le JSON ici...'),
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
            child: Text(AppLang.tr('استرجاع', 'Restaurer')),
          ),
        ],
      ),
    );
    if (ok != true || ctrl.text.trim().isEmpty) return;
    setState(() => _isBusy = true);
    try {
      await FbSalesDatabase.instance.importDatabaseFromJson(ctrl.text.trim());
      if (!mounted) return;
      _showMsg(AppLang.tr('تم استرجاع البيانات بنجاح.', 'Données restaurées.'));
    } catch (e) {
      if (!mounted) return;
      _showMsg('Error: $e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final hasCustomLogo =
        _logoPath != null && _logoPath!.isNotEmpty && File(_logoPath!).existsSync();

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLang.tr('الإعدادات العامة', 'Paramètres généraux')),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (_isBusy) const LinearProgressIndicator(),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: hasCustomLogo
                                  ? Image.file(
                                      File(_logoPath!),
                                      width: 58,
                                      height: 58,
                                      fit: BoxFit.cover,
                                    )
                                  : Image.asset(
                                      'assets/logo.jpg',
                                      width: 58,
                                      height: 58,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickLogoFromGallery,
                                icon: const Icon(Icons.image_outlined),
                                label: Text(AppLang.tr('تغيير الشعار من الهاتف', 'Changer le logo')),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _storeNameCtrl,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('اسم المتجر', 'Nom de la boutique'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _subTitleCtrl,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('الوصف الفرعي', 'Sous-titre'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('رقم الهاتف / واتساب', 'Téléphone / WhatsApp'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _fbPageCtrl,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('صفحة فيسبوك', 'Page Facebook'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _addressCtrl,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('العنوان', 'Adresse'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          AppLang.tr('تفضيلات التوصيل والطباعة', 'Livraison & Impression'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          value: _defaultCourier,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('شركة التوصيل الافتراضية', 'Société par défaut'),
                          ),
                          items: algerianCouriers
                              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _defaultCourier = v);
                          },
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: _paperSize,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('مقاس ورق وصل التسليم PDF', 'Format papier PDF'),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'A4', child: Text('A4 (ورق عادي)')),
                            DropdownMenuItem(value: '80mm', child: Text('80mm (طابعة حرارية)')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _paperSize = v);
                          },
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _freeDeliveryCtrl,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: AppLang.tr('توصيل مجاني من (دج)', 'Livraison gratuite dès'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _defaultRetourCtrl,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: AppLang.tr('تكلفة الروتور الافتراضية', 'Coût retour défaut'),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _pdfFooterCtrl,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('عبارة أسفل وصل التسليم PDF', 'Note bas du Bon PDF'),
                            hintText: 'شكراً لتعاملكم معنا — الاستبدال خلال 48 ساعة',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _whatsappTemplateCtrl,
                          maxLines: 2,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('قالب رسالة واتساب', 'Modèle WhatsApp'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<int>(
                          value: _startTab,
                          decoration: InputDecoration(
                            labelText: AppLang.tr('شاشة البداية عند الفتح', 'Écran de démarrage'),
                          ),
                          items: [
                            DropdownMenuItem(value: 0, child: Text(AppLang.tr('الطلبيات', 'Commandes'))),
                            DropdownMenuItem(value: 1, child: Text(AppLang.tr('المخزون', 'Stock'))),
                            DropdownMenuItem(value: 2, child: Text(AppLang.tr('الفائدة', 'Bénéfice'))),
                            DropdownMenuItem(value: 3, child: Text(AppLang.tr('المزيد', 'Plus'))),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _startTab = v);
                          },
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _yalidineIdCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Yalidine API ID (اختياري للربط المباشر)',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _yalidineTokenCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Yalidine API Token',
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _isBusy ? null : _saveAllSettings,
                          icon: const Icon(Icons.save_outlined),
                          label: Text(AppLang.tr('حفظ جميع الإعدادات', 'Tout enregistrer')),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Column(
                    children: [
                      ValueListenableBuilder<bool>(
                        valueListenable: AppLang.darkMode,
                        builder: (context, isDark, _) => SwitchListTile(
                          secondary: const Icon(Icons.dark_mode_outlined),
                          title: Text(AppLang.tr('الوضع الليلي (Dark Mode)', 'Mode sombre')),
                          value: isDark,
                          onChanged: (val) => AppLang.setDarkMode(val),
                        ),
                      ),
                      const Divider(height: 1),
                      ValueListenableBuilder<bool>(
                        valueListenable: AppLang.compactMode,
                        builder: (context, isCompact, _) => SwitchListTile(
                          secondary: const Icon(Icons.density_small_outlined),
                          title: Text(AppLang.tr('وضع العرض المضغوط (Compact)', 'Mode d’affichage compact')),
                          subtitle: Text(AppLang.tr('يعرض صفوفاً أكثر في الشاشة الواحدة', 'Affiche plus d’éléments à l’écran')),
                          value: isCompact,
                          onChanged: (val) => AppLang.setCompactMode(val),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.language),
                        title: Text(
                          AppLang.tr(
                            'اللغة: العربية (اضغط للتبديل للفرنسية)',
                            'Langue : Français (Passer en Arabe)',
                          ),
                        ),
                        onTap: () async {
                          await AppLang.toggle();
                          if (mounted) setState(() {});
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.local_shipping_outlined),
                        title: Text(AppLang.tr('أسعار توصيل الـ 58 ولاية', 'Tarifs des 58 wilayas')),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const WilayaRatesScreen()),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.lock_outline),
                        title: Text(AppLang.tr('قفل الأرباح برمز سري (PIN)', 'Code PIN bénéfices')),
                        onTap: _configurePinDialog,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.badge_outlined),
                        title: Text(AppLang.tr('رمز الكاشير / العامل (Staff PIN)', 'Code PIN Employé')),
                        subtitle: Text(AppLang.tr(
                          'يخفي شاشة الأرباح وسعر الشراء عن العامل',
                          'Masque les bénéfices et prix d’achat',
                        )),
                        onTap: _configureStaffPinDialog,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.backup_outlined),
                        title: Text(AppLang.tr('نسخ احتياطي للبيانات (JSON)', 'Sauvegarde JSON')),
                        onTap: _isBusy ? null : _copyJsonBackup,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.restore_outlined),
                        title: Text(AppLang.tr('استرجاع نسخة احتياطية (JSON)', 'Restaurer JSON')),
                        onTap: _isBusy ? null : _restoreJsonBackupDialog,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.table_chart_outlined),
                        title: Text(AppLang.tr('تصدير الطلبيات (CSV)', 'Exporter CSV')),
                        onTap: _isBusy ? null : _copyCsvOrders,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _configureStaffPinDialog() async {
    final currentPin = await FbSalesDatabase.instance.getStaffPinCode();
    final ctrl = TextEditingController(text: currentPin ?? '');
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLang.tr('رمز الكاشير / العامل (Staff PIN)', 'Code PIN Employé')),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          obscureText: true,
          decoration: InputDecoration(
            hintText: AppLang.tr(
              'أدخل 4 أرقام للعامل (أو اتركه فارغاً للإلغاء)',
              '4 chiffres (laisser vide pour désactiver)',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLang.tr('إلغاء', 'Annuler')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppLang.tr('حفظ', 'Enregistrer')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await FbSalesDatabase.instance.setStaffPinCode(ctrl.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ctrl.text.trim().isEmpty
              ? AppLang.tr('تم إلغاء رمز الكاشير.', 'PIN employé désactivé.')
              : AppLang.tr('تم حفظ رمز الكاشير بنجاح.', 'PIN employé enregistré.'),
        ),
      ),
    );
  }

}
