import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'fb_sales_models.dart';

class CatalogPdfService {
  static Future<void> printOrShareCatalog(List<Product> products) async {
    final available = products.where((p) => p.stockAvailable > 0).toList();
    final pdfBytes = await buildCatalogPdf(available);
    await Printing.layoutPdf(
      name: 'la_bella_catalog.pdf',
      onLayout: (_) async => pdfBytes,
    );
  }

  static Future<Uint8List> buildCatalogPdf(List<Product> products) async {
    final doc = pw.Document();

    pw.Font? arabicRegular;
    pw.Font? arabicBold;
    pw.Font? latinRegular;
    pw.Font? latinBold;
    try {
      arabicRegular = await PdfGoogleFonts.notoSansArabicRegular();
      arabicBold = await PdfGoogleFonts.notoSansArabicBold();
      latinRegular = await PdfGoogleFonts.robotoRegular();
      latinBold = await PdfGoogleFonts.robotoBold();
    } catch (_) {}

    final fallbackReg = <pw.Font>[
      if (latinRegular != null) latinRegular else pw.Font.helvetica(),
    ];
    final fallbackBold = <pw.Font>[
      if (latinBold != null) latinBold else pw.Font.helveticaBold(),
    ];

    pw.MemoryImage? logoImage;
    try {
      final data = await rootBundle.load('assets/logo.jpg');
      logoImage = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {}

    final primaryColor = PdfColor.fromHex('#5A1846');
    final surfaceColor = PdfColor.fromHex('#FDF6F7');
    final borderColor = PdfColor.fromHex('#D8B4BC');

    final baseStyle = pw.TextStyle(
      font: arabicRegular ?? latinRegular ?? pw.Font.helvetica(),
      fontFallback: fallbackReg,
      fontSize: 10.5,
      color: PdfColors.grey900,
    );
    final boldStyle = pw.TextStyle(
      font: arabicBold ?? latinBold ?? pw.Font.helveticaBold(),
      fontFallback: fallbackBold,
      fontWeight: pw.FontWeight.bold,
      fontSize: 10.5,
      color: PdfColors.grey900,
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(
          base: arabicRegular ?? latinRegular ?? pw.Font.helvetica(),
          bold: arabicBold ?? latinBold ?? pw.Font.helveticaBold(),
          fontFallback: fallbackReg,
        ),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Catalogue LA BELLA By El Pedri',
                    style: boldStyle.copyWith(fontSize: 16, color: primaryColor),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text('Tél / WhatsApp : 0550315154  |  شارع دبي، العلمة', style: baseStyle),
                  pw.Text('Facebook : La bella', style: baseStyle),
                ],
              ),
              if (logoImage != null)
                pw.SizedBox(
                  width: 70,
                  height: 70,
                  child: pw.Image(logoImage, fit: pw.BoxFit.cover),
                ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Table(
            border: pw.TableBorder.all(color: borderColor),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.5),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(3.5),
              3: const pw.FlexColumnWidth(0.7),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: primaryColor),
                children: [
                  _cell('Prix (DA)', boldStyle.copyWith(color: PdfColors.white), center: true),
                  _cell('Catégorie', boldStyle.copyWith(color: PdfColors.white), center: true),
                  _cell('Produit / المنتج', boldStyle.copyWith(color: PdfColors.white)),
                  _cell('N°', boldStyle.copyWith(color: PdfColors.white), center: true),
                ],
              ),
              ...products.asMap().entries.map((entry) {
                final i = entry.key + 1;
                final p = entry.value;
                return pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: i.isEven ? surfaceColor : PdfColors.white,
                  ),
                  children: [
                    _cell('${p.sellPrice.toStringAsFixed(0)} DA', boldStyle, center: true),
                    _cell(p.category.isEmpty ? '-' : p.category, baseStyle, center: true),
                    _cell(p.displayName, baseStyle),
                    _cell('$i', baseStyle, center: true),
                  ],
                );
              }),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _cell(String text, pw.TextStyle style, {bool center = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        textAlign: center ? pw.TextAlign.center : pw.TextAlign.right,
        style: style,
      ),
    );
  }
}
