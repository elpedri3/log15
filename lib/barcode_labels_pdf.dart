import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'fb_sales_models.dart';

class BarcodeLabelsPdf {
  static Future<Uint8List> buildStickersPdf({
    required List<Product> products,
    int copiesPerProduct = 4,
    String storeName = 'LA BELLA By El Pedri',
  }) async {
    final arabicFont = await PdfGoogleFonts.notoSansArabicRegular();
    final arabicBold = await PdfGoogleFonts.notoSansArabicBold();
    final latinFont = await PdfGoogleFonts.robotoRegular();
    final latinBold = await PdfGoogleFonts.robotoBold();

    final pdf = pw.Document();
    final items = <Product>[];
    for (final p in products) {
      for (int i = 0; i < copiesPerProduct; i++) {
        items.add(p);
      }
    }

    const perPage = 18;
    for (int offset = 0; offset < items.length; offset += perPage) {
      final chunk = items.sublist(
        offset,
        (offset + perPage) > items.length ? items.length : offset + perPage,
      );

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(16),
          theme: pw.ThemeData.withFont(
            base: arabicFont,
            bold: arabicBold,
            fontFallback: [latinFont, latinBold],
          ),
          build: (ctx) {
            return pw.GridView(
              crossAxisCount: 3,
              childAspectRatio: 0.62,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              children: chunk.map((p) {
                final code = (p.barcode != null && p.barcode!.trim().isNotEmpty)
                    ? p.barcode!.trim()
                    : 'LB-${(p.id ?? 0).toString().padLeft(5, '0')}';

                return pw.Container(
                  padding: const pw.EdgeInsets.all(6),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey400, width: 0.7),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Column(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        storeName,
                        maxLines: 1,
                        style: pw.TextStyle(
                          fontSize: 7,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromInt(0xFF5A1846),
                        ),
                      ),
                      pw.Directionality(
                        textDirection: pw.TextDirection.rtl,
                        child: pw.Text(
                          p.displayName,
                          maxLines: 2,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.BarcodeWidget(
                        barcode: pw.Barcode.code128(),
                        data: code,
                        width: 120,
                        height: 36,
                        drawText: true,
                        textStyle: const pw.TextStyle(fontSize: 7),
                      ),
                      pw.Text(
                        '${p.sellPrice.toStringAsFixed(0)} DA',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromInt(0xFF5A1846),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      );
    }

    return pdf.save();
  }

  static Future<void> shareOrPrintStickers({
    required List<Product> products,
    int copiesPerProduct = 4,
    String storeName = 'LA BELLA By El Pedri',
  }) async {
    final bytes = await buildStickersPdf(
      products: products,
      copiesPerProduct: copiesPerProduct,
      storeName: storeName,
    );
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: 'la_bella_barcode_stickers.pdf',
    );
  }
}
