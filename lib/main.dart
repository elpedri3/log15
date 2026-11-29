import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'app_locale.dart';
import 'fb_sales_database.dart';
import 'inventory_screen.dart';
import 'more_features_screen.dart';
import 'net_profit_screen.dart';
import 'orders_pipeline_screen.dart';
import 'settings_backup_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLang.loadSaved();
  runApp(const FbSalesApp());
}

class FbSalesApp extends StatelessWidget {
  const FbSalesApp({super.key});

  static const Color plumPrimary = Color(0xFF5A1846);
  static const Color roseGoldAccent = Color(0xFFB8863B);
  static const Color blushBackground = Color(0xFFFDF6F7);
  static const Color softRoseSurface = Color(0xFFFFFBFB);
  static const Color borderTint = Color(0xFFEAD2D8);

  @override
  Widget build(BuildContext context) {
    final lightScheme = ColorScheme.fromSeed(
      seedColor: plumPrimary,
      primary: plumPrimary,
      secondary: roseGoldAccent,
      surface: softRoseSurface,
    );

    final darkScheme = ColorScheme.fromSeed(
      seedColor: plumPrimary,
      brightness: Brightness.dark,
      primary: const Color(0xFFD884B8),
      secondary: roseGoldAccent,
    );

    return ValueListenableBuilder<String>(
      valueListenable: AppLang.current,
      builder: (context, lang, _) {
        final isFr = lang == 'fr';
        return ValueListenableBuilder<bool>(
          valueListenable: AppLang.darkMode,
          builder: (context, isDark, _) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'LA BELLA - Gestion Ventes',
              themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
              darkTheme: ThemeData(
                useMaterial3: true,
                colorScheme: darkScheme,
                appBarTheme: const AppBarTheme(
                  backgroundColor: Color(0xFF2B1022),
                  foregroundColor: Colors.white,
                ),
              ),
              theme: ThemeData(
                useMaterial3: true,
                colorScheme: lightScheme,
                scaffoldBackgroundColor: blushBackground,
                appBarTheme: const AppBarTheme(
                  backgroundColor: plumPrimary,
                  foregroundColor: Colors.white,
                  centerTitle: false,
                  elevation: 0,
                  iconTheme: IconThemeData(color: Colors.white),
                  actionsIconTheme: IconThemeData(color: Colors.white),
                  titleTextStyle: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                tabBarTheme: const TabBarThemeData(
                  labelColor: Colors.white,
                  unselectedLabelColor: Color(0xFFEAD2D8),
                  indicatorColor: roseGoldAccent,
                ),
                floatingActionButtonTheme: const FloatingActionButtonThemeData(
                  backgroundColor: plumPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                ),
                inputDecorationTheme: InputDecorationTheme(
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: borderTint),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: borderTint),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: plumPrimary, width: 1.5),
                  ),
                ),
                navigationBarTheme: NavigationBarThemeData(
                  backgroundColor: Colors.white,
                  indicatorColor: const Color(0xFFF3DCE2),
                  iconTheme: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return const IconThemeData(color: plumPrimary);
                    }
                    return const IconThemeData(color: Colors.black54);
                  }),
                  labelTextStyle: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return const TextStyle(
                        color: plumPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      );
                    }
                    return const TextStyle(color: Colors.black54, fontSize: 12);
                  }),
                ),
              ),
              builder: (context, child) {
                return Directionality(
                  textDirection: isFr ? TextDirection.ltr : TextDirection.rtl,
                  child: child ?? const SizedBox.shrink(),
                );
              },
              home: const SplashScreen(),
            );
          },
        );
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  String _storeName = 'LA BELLA By El Pedri';
  String _subTitle = 'HAIR & SKIN CARE';
  String _phone = '0550315154';
  String _address = 'شارع دبي، العلمة';
  String? _customLogoPath;
  int _startTab = 0;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
    _loadAndNavigate();
  }

  Future<void> _loadAndNavigate() async {
    final store = await FbSalesDatabase.instance.getStoreSettings();
    final tabStr = await FbSalesDatabase.instance.getSetting('start_tab');
    final startTab = int.tryParse(tabStr ?? '0') ?? 0;
    if (mounted) {
      setState(() {
        _storeName = store['store_name'] ?? _storeName;
        _subTitle = store['store_subtitle'] ?? _subTitle;
        _phone = store['store_phone'] ?? _phone;
        _address = store['store_address'] ?? _address;
        _customLogoPath = store['store_logo_path'];
        _startTab = startTab.clamp(0, 3);
      });
    }

    final adminPin = await FbSalesDatabase.instance.getPinCode();
    final staffPin = await FbSalesDatabase.instance.getStaffPinCode();
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    if (staffPin != null && staffPin.isNotEmpty) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => PinGateScreen(
            adminPin: adminPin,
            staffPin: staffPin,
            initialIndex: _startTab,
          ),
        ),
      );
    } else {
      AppLang.isStaffMode.value = false;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => MainNavigationShell(initialIndex: _startTab),
        ),
      );
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasCustomLogo =
        _customLogoPath != null && _customLogoPath!.isNotEmpty && File(_customLogoPath!).existsSync();

    return Scaffold(
      body: Center(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: FbSalesApp.roseGoldAccent,
                    width: 2,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: hasCustomLogo
                      ? Image.file(
                          File(_customLogoPath!),
                          width: 170,
                          height: 170,
                          fit: BoxFit.cover,
                        )
                      : Image.asset(
                          'assets/logo.jpg',
                          width: 170,
                          height: 170,
                          fit: BoxFit.cover,
                        ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                _storeName,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _subTitle,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 13,
                  letterSpacing: 1.8,
                  fontWeight: FontWeight.w600,
                  color: FbSalesApp.roseGoldAccent,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                '$_phone  •  $_address',
                style: const TextStyle(fontSize: 13, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  final int initialIndex;
  const MainNavigationShell({super.key, this.initialIndex = 0});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  late int _currentIndex;
  int _pendingCount = 0;
  int _stockAlertsCount = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _refreshBadges();
  }

  bool _backupChecked = false;

  Future<void> _refreshBadges() async {
    final pending = await FbSalesDatabase.instance.getPendingOrdersCount();
    final alerts = await FbSalesDatabase.instance.getStockAlertsCount();
    if (!_backupChecked) {
      _backupChecked = true;
      _checkBackupReminder();
    }
    if (!mounted) return;
    setState(() {
      _pendingCount = pending;
      _stockAlertsCount = alerts;
    });
  }

  Future<void> _checkBackupReminder() async {
    if (AppLang.isStaffMode.value) return;
    final last = await FbSalesDatabase.instance.getSetting('last_backup_at');
    final parsed = last != null ? DateTime.tryParse(last) : null;
    final needsBackup = parsed == null || DateTime.now().difference(parsed).inDays >= 7;
    if (needsBackup && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 6),
            content: Text(AppLang.tr(
              'تذكير: مرّ أكثر من 7 أيام دون أخذ نسخة احتياطية للبيانات.',
              'Rappel: plus de 7 jours sans sauvegarde.',
            )),
            action: SnackBarAction(
              label: AppLang.tr('حفظ الآن', 'Sauvegarder'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsBackupScreen()),
                );
              },
            ),
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isStaff = AppLang.isStaffMode.value;
    final screens = [
      OrdersPipelineScreen(onOrdersChanged: _refreshBadges),
      const InventoryScreen(),
      if (!isStaff) const NetProfitScreen(),
      const MoreFeaturesScreen(),
    ];
    final safeIndex = _currentIndex.clamp(0, screens.length - 1);

    return Scaffold(
      body: IndexedStack(
        index: safeIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
          _refreshBadges();
        },
        destinations: [
          NavigationDestination(
            icon: Badge.count(
              count: _pendingCount,
              isLabelVisible: _pendingCount > 0,
              child: const Icon(Icons.local_shipping_outlined),
            ),
            selectedIcon: Badge.count(
              count: _pendingCount,
              isLabelVisible: _pendingCount > 0,
              child: const Icon(Icons.local_shipping),
            ),
            label: AppLang.tr('الطلبيات', 'Commandes'),
          ),
          NavigationDestination(
            icon: Badge.count(
              count: _stockAlertsCount,
              isLabelVisible: _stockAlertsCount > 0,
              backgroundColor: Colors.orange,
              child: const Icon(Icons.inventory_2_outlined),
            ),
            selectedIcon: Badge.count(
              count: _stockAlertsCount,
              isLabelVisible: _stockAlertsCount > 0,
              backgroundColor: Colors.orange,
              child: const Icon(Icons.inventory_2),
            ),
            label: AppLang.tr('المخزون', 'Stock'),
          ),
          if (!isStaff)
            NavigationDestination(
              icon: const Icon(Icons.analytics_outlined),
              selectedIcon: const Icon(Icons.analytics),
              label: AppLang.tr('الفائدة', 'Bénéfice'),
            ),
          NavigationDestination(
            icon: const Icon(Icons.apps_outlined),
            selectedIcon: const Icon(Icons.apps),
            label: AppLang.tr('المزيد', 'Plus'),
          ),
        ],
      ),
    );
  }
}


class PinGateScreen extends StatefulWidget {
  final String? adminPin;
  final String staffPin;
  final int initialIndex;

  const PinGateScreen({
    super.key,
    required this.adminPin,
    required this.staffPin,
    required this.initialIndex,
  });

  @override
  State<PinGateScreen> createState() => _PinGateScreenState();
}

class _PinGateScreenState extends State<PinGateScreen> {
  final _ctrl = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _unlock() {
    final entered = _ctrl.text.trim();
    if (widget.adminPin != null && entered == widget.adminPin) {
      AppLang.isStaffMode.value = false;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => MainNavigationShell(initialIndex: widget.initialIndex),
        ),
      );
      return;
    }
    if (entered == widget.staffPin) {
      AppLang.isStaffMode.value = true;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => const MainNavigationShell(initialIndex: 0),
        ),
      );
      return;
    }
    setState(() => _err = AppLang.tr('الرمز غير صحيح', 'Code PIN incorrect'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLang.tr('تسجيل الدخول', 'Connexion'))),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline, size: 56, color: FbSalesApp.plumPrimary),
            const SizedBox(height: 16),
            Text(
              AppLang.tr('أدخل رمز المدير أو رمز الكاشير', 'Entrez le code PIN (Admin ou Employé)'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _ctrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                hintText: '••••',
                errorText: _err,
              ),
              onSubmitted: (_) => _unlock(),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _unlock,
                child: Text(AppLang.tr('دخول', 'Entrer')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
