import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'app_locale.dart';
import 'fb_sales_models.dart';

class VisualMatchResult {
  final Product product;
  final double similarityPercent;

  const VisualMatchResult({
    required this.product,
    required this.similarityPercent,
  });
}

class VisualProductMatcher {
  static const int _gridSize = 12;

  /// Computes a lightweight 12x12 downscaled RGB signature offline via dart:ui.
  static Future<String?> computeSignature(String imagePath) async {
    try {
      final file = File(imagePath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: _gridSize,
        targetHeight: _gridSize,
      );
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      frame.image.dispose();
      if (byteData == null) return null;

      final rgba = byteData.buffer.asUint8List();
      final values = <int>[];
      // Sample every pixel R,G,B (skip A)
      for (int i = 0; i + 2 < rgba.length; i += 4) {
        values.add(rgba[i]);
        values.add(rgba[i + 1]);
        values.add(rgba[i + 2]);
      }
      return values.join(',');
    } catch (_) {
      return null;
    }
  }

  static List<int> _parseSig(String sig) {
    return sig
        .split(',')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
  }

  static double _similarity(List<int> a, List<int> b) {
    final len = min(a.length, b.length);
    if (len == 0) return 0;
    double diffSum = 0;
    for (int i = 0; i < len; i++) {
      diffSum += (a[i] - b[i]).abs();
    }
    final maxDiff = len * 255.0;
    return ((1.0 - (diffSum / maxDiff)) * 100.0).clamp(0, 100);
  }

  static Future<List<VisualMatchResult>> findTopMatches(
    String queryImagePath,
    List<Product> products,
  ) async {
    final querySigStr = await computeSignature(queryImagePath);
    if (querySigStr == null) return [];
    final queryVec = _parseSig(querySigStr);

    final results = <VisualMatchResult>[];
    for (final p in products) {
      String? sig = p.imageSig;
      if ((sig == null || sig.isEmpty) && p.imagePath != null) {
        sig = await computeSignature(p.imagePath!);
      }
      if (sig == null || sig.isEmpty) continue;
      final score = _similarity(queryVec, _parseSig(sig));
      results.add(VisualMatchResult(product: p, similarityPercent: score));
    }

    results.sort((a, b) => b.similarityPercent.compareTo(a.similarityPercent));
    return results.take(3).toList();
  }

  /// Opens the phone camera, captures a photo, and lets the user pick
  /// from the top visually matching products saved in inventory.
  static Future<Product?> captureAndMatch(
    BuildContext context,
    List<Product> products,
  ) async {
    final withPhotos = products
        .where((p) =>
            (p.imagePath != null && File(p.imagePath!).existsSync()) ||
            (p.imageSig != null && p.imageSig!.isNotEmpty))
        .toList();

    if (withPhotos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLang.tr(
              'أضف صوراً لمنتجاتك في المخزون أولاً ليتمكن التطبيق من التعرف عليها.',
              'Ajoutez d\'abord des photos à vos produits dans le stock.',
            ),
          ),
        ),
      );
      return null;
    }

    final picker = ImagePicker();
    final photo = await picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 480,
      imageQuality: 75,
    );
    if (photo == null || !context.mounted) return null;

    final matches = await findTopMatches(photo.path, withPhotos);
    if (!context.mounted) return null;

    if (matches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLang.tr('لم يتم العثور على منتج مطابق.', 'Aucun produit trouvé.'),
          ),
        ),
      );
      return null;
    }

    return showDialog<Product>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            AppLang.tr('أقرب المنتجات المطابقة للصورة', 'Produits correspondants'),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: matches.length,
              itemBuilder: (context, idx) {
                final m = matches[idx];
                return ListTile(
                  leading: (m.product.imagePath != null &&
                          File(m.product.imagePath!).existsSync())
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(m.product.imagePath!),
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                          ),
                        )
                      : const Icon(Icons.inventory_2_outlined),
                  title: Text(
                    m.product.displayName,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${m.product.sellPrice.toStringAsFixed(0)} دج  •  ${AppLang.tr('تطابق', 'Match')}: ${m.similarityPercent.toStringAsFixed(0)}%',
                  ),
                  onTap: () => Navigator.pop(context, m.product),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(AppLang.tr('إلغاء', 'Annuler')),
            ),
          ],
        );
      },
    );
  }
}
