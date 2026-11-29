import 'package:flutter/material.dart';
import 'fb_sales_database.dart';

class AppLang {
  static final ValueNotifier<String> current = ValueNotifier<String>('ar');
  static final ValueNotifier<bool> darkMode = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> isStaffMode = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> compactMode = ValueNotifier<bool>(false);

  static bool get isFrench => current.value == 'fr';

  static String tr(String ar, String fr) => isFrench ? fr : ar;

  static Future<void> loadSaved() async {
    final saved = await FbSalesDatabase.instance.getSetting('app_lang');
    if (saved == 'fr' || saved == 'ar') {
      current.value = saved!;
    }
    final dark = await FbSalesDatabase.instance.getSetting('dark_mode');
    darkMode.value = (dark == '1');
    final compact = await FbSalesDatabase.instance.getSetting('ui_compact_mode');
    compactMode.value = (compact == '1');
  }

  static Future<void> toggle() async {
    final next = isFrench ? 'ar' : 'fr';
    current.value = next;
    await FbSalesDatabase.instance.setSetting('app_lang', next);
  }

  static Future<void> setDarkMode(bool enabled) async {
    darkMode.value = enabled;
    await FbSalesDatabase.instance.setSetting('dark_mode', enabled ? '1' : '0');
  }

  static Future<void> setCompactMode(bool enabled) async {
    compactMode.value = enabled;
    await FbSalesDatabase.instance
        .setSetting('ui_compact_mode', enabled ? '1' : '0');
  }
}
