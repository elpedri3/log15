import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'app_locale.dart';
import 'fb_sales_database.dart';
import 'fb_sales_models.dart';

class BonLivraisonPdfService {
  static Future<void> printOrShareOrder(
    SalesOrder order, {
    String? documentTitle,
    bool isThermal80 = false,
  }) async {
    final title = documentTitle ??
        (AppLang.isFrench
            ? 'BON DE LIVRAISON'
            : 'وصل تسليم / BON DE LIVRAISON');
    final pdfBytes = await buildPdf(order, documentTitle: title, isThermal80: isThermal80);
    final fileName = 'bon_livraison_${order.id ?? 'proforma'}.pdf';
    await Printing.layoutPdf(
      name: fileName,
      onLayout: (PdfPageFormat format) async => pdfBytes,
    );
  }

  static Future<Uint8List> buildPdf(
    SalesOrder order, {
    String documentTitle = 'وصل تسليم / BON DE LIVRAISON',
    bool isThermal80 = false,
  }) async {
    final store = await FbSalesDatabase.instance.getStoreSettings();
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
      final customLogo = store['store_logo_path'] ?? '';
      if (customLogo.isNotEmpty && File(customLogo).existsSync()) {
        logoImage = pw.MemoryImage(await File(customLogo).readAsBytes());
      } else {
        final data = await rootBundle.load('assets/logo.jpg');
        logoImage = pw.MemoryImage(data.buffer.asUint8List());
      }
    } catch (_) {
      logoImage = null;
    }
    final paperPref = (await FbSalesDatabase.instance.getSetting('paper_size')) ?? 'A4';
    final pageFormat = (isThermal80 || paperPref == '80mm') ? PdfPageFormat.roll80 : PdfPageFormat.a4;
    final footerNote = (store['pdf_footer_note'] ?? '').trim();

    final primaryColor = PdfColor.fromHex('#5A1846');
    final accentColor = PdfColor.fromHex('#B8863B');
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
    final latinTitleStyle = pw.TextStyle(
      font: latinBold ?? pw.Font.helveticaBold(),
      fontFallback: [if (arabicBold != null) arabicBold],
      fontWeight: pw.FontWeight.bold,
      fontSize: 18,
      color: primaryColor,
    );

    final productsSubtotal = order.items.fold<double>(
      0,
      (sum, item) => sum + item.lineTotal,
    );

    final formattedDate =
        '${order.createdAt.year}-${order.createdAt.month.toString().padLeft(2, '0')}-${order.createdAt.day.toString().padLeft(2, '0')}';

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(24),
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(
          base: arabicRegular ?? latinRegular ?? pw.Font.helvetica(),
          bold: arabicBold ?? latinBold ?? pw.Font.helveticaBold(),
          fontFallback: fallbackReg,
        ),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          store['store_name'] ?? 'LA BELLA By El Pedri',
                          textDirection: pw.TextDirection.ltr,
                          style: latinTitleStyle,
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          store['store_subtitle'] ?? 'HAIR & SKIN CARE',
                          textDirection: pw.TextDirection.ltr,
                          style: pw.TextStyle(
                            font: latinBold ?? pw.Font.helveticaBold(),
                            fontSize: 10,
                            color: accentColor,
                          ),
                        ),
                        pw.SizedBox(height: 6),
                        pw.Text('الهاتف / Tél : ${store['store_phone']}', style: baseStyle),
                        pw.Text('Facebook : ${store['store_facebook']}', style: baseStyle),
                        pw.Text('العنوان : ${store['store_address']}', style: baseStyle),
                      ],
                    ),
                  ),
                  if (logoImage != null)
                    pw.Container(
                      width: 95,
                      height: 95,
                      decoration: pw.BoxDecoration(
                        borderRadius: pw.BorderRadius.circular(8),
                        border: pw.Border.all(color: borderColor),
                      ),
                      child: pw.ClipRRect(
                        horizontalRadius: 8,
                        verticalRadius: 8,
                        child: pw.Image(logoImage, fit: pw.BoxFit.cover),
                      ),
                    ),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Divider(color: primaryColor, thickness: 2),
              pw.SizedBox(height: 10),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: pw.BoxDecoration(
                  color: surfaceColor,
                  border: pw.Border.all(color: borderColor),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      documentTitle,
                      style: boldStyle.copyWith(fontSize: 13, color: primaryColor),
                    ),
                    pw.Text(
                      'N° ${order.id ?? '-'}  |  $formattedDate',
                      textDirection: pw.TextDirection.ltr,
                      style: boldStyle.copyWith(fontSize: 10),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: borderColor),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'معلومات الزبون والتوصيل / Client & Livraison',
                      style: boldStyle.copyWith(color: primaryColor),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'الاسم / Nom : ${order.customerName.isEmpty ? '________________' : order.customerName}',
                          style: baseStyle,
                        ),
                        pw.Text(
                          'الهاتف / Tél : ${order.phone.isEmpty ? '____________' : order.phone}',
                          style: baseStyle,
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 4),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'الولاية / Wilaya : ${order.wilaya.isEmpty ? '____________' : order.wilaya}',
                          style: baseStyle,
                        ),
                        pw.Text(
                          order.deliveryType == DeliveryType.local
                              ? 'التوصيل : محلي / Local'
                              : 'شركة التوصيل : ${order.courierName.isEmpty ? 'Livraison' : order.courierName}',
                          style: baseStyle,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),
              pw.Table(
                border: pw.TableBorder.all(color: borderColor),
                columnWidths: {
                  0: const pw.FlexColumnWidth(1.5),
                  1: const pw.FlexColumnWidth(1.5),
                  2: const pw.FlexColumnWidth(1),
                  3: const pw.FlexColumnWidth(3.5),
                  4: const pw.FlexColumnWidth(0.7),
                },
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: primaryColor),
                    children: [
                      _headerCell('Total (DA)', boldStyle),
                      _headerCell('P.U (DA)', boldStyle),
                      _headerCell('Qté', boldStyle),
                      _headerCell('المنتج / Désignation', boldStyle),
                      _headerCell('N°', boldStyle),
                    ],
                  ),
                  ...order.items.asMap().entries.map((entry) {
                    final idx = entry.key + 1;
                    final item = entry.value;
                    final bg = idx.isEven ? surfaceColor : PdfColors.white;
                    return pw.TableRow(
                      decoration: pw.BoxDecoration(color: bg),
                      children: [
                        _bodyCell(item.lineTotal.toStringAsFixed(0), baseStyle, center: true),
                        _bodyCell(item.unitSellPrice.toStringAsFixed(0), baseStyle, center: true),
                        _bodyCell('${item.quantity}', baseStyle, center: true),
                        _bodyCell(item.productName ?? 'Produit #${item.productId}', baseStyle),
                        _bodyCell('$idx', baseStyle, center: true),
                      ],
                    );
                  }),
                ],
              ),
              pw.SizedBox(height: 14),
              pw.Align(
                alignment: pw.Alignment.centerLeft,
                child: pw.Container(
                  width: 230,
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: borderColor),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    children: [
                      _totalRow(
                        'مجموع المنتجات / Sous-total :',
                        '${productsSubtotal.toStringAsFixed(0)} DA',
                        baseStyle,
                      ),
                      pw.Divider(height: 1, color: borderColor),
                      _totalRow(
                        'التوصيل / Livraison :',
                        order.freeDelivery ? 'مجاني / Gratuit' : '${order.deliveryFee.toStringAsFixed(0)} DA',
                        baseStyle,
                      ),
                      if (order.discountAmount > 0) ...[
                        pw.Divider(height: 1, color: borderColor),
                        _totalRow(
                          'التخفيض / Remise :',
                          '- ${order.discountAmount.toStringAsFixed(0)} DA',
                          baseStyle,
                        ),
                      ],
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        color: primaryColor,
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                              'المجموع / Total :',
                              style: boldStyle.copyWith(color: PdfColors.white),
                            ),
                            pw.Text(
                              '${order.totalAmount.toStringAsFixed(0)} DA',
                              style: boldStyle.copyWith(color: PdfColors.white),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (footerNote.isNotEmpty) ...[
                pw.SizedBox(height: 10),
                pw.Center(child: pw.Text(footerNote, style: baseStyle.copyWith(fontSize: 9.5, color: primaryColor))),
              ],
              pw.Spacer(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  pw.Column(
                    children: [
                      pw.Text('توقيع المحل / Cachet LA BELLA', style: boldStyle),
                      pw.SizedBox(height: 36),
                      pw.Container(width: 140, height: 1, color: borderColor),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text('توقيع المستلم / Signature Client', style: boldStyle),
                      pw.SizedBox(height: 36),
                      pw.Container(width: 140, height: 1, color: borderColor),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _headerCell(String text, pw.TextStyle boldStyle) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: boldStyle.copyWith(color: PdfColors.white, fontSize: 9.5),
      ),
    );
  }

  static pw.Widget _bodyCell(
    String text,
    pw.TextStyle baseStyle, {
    bool center = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        textAlign: center ? pw.TextAlign.center : pw.TextAlign.right,
        style: baseStyle.copyWith(fontSize: 10),
      ),
    );
  }

  static pw.Widget _totalRow(String label, String value, pw.TextStyle style) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: style.copyWith(fontSize: 9.5)),
          pw.Text(value, style: style),
        ],
      ),
    );
  }

  static Future<void> printOrShareBatch(List<SalesOrder> orders) async {
    if (orders.isEmpty) return;
    final pdf = pw.Document();
    for (final order in orders) {
      final singleBytes = await buildPdf(order);
      // Use separate pages via Printing.layoutPdf per order or combined summary
    }
    // Build combined multi-order summary & slips
    final arabicFont = await PdfGoogleFonts.notoSansArabicRegular();
    final arabicBold = await PdfGoogleFonts.notoSansArabicBold();
    final latinFont = await PdfGoogleFonts.robotoRegular();
    final latinBold = await PdfGoogleFonts.robotoBold();

    for (final order in orders) {
      final productsSubtotal = order.items.fold<double>(0, (s, i) => s + i.lineTotal);
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          theme: pw.ThemeData.withFont(
            base: arabicFont,
            bold: arabicBold,
            fontFallback: [latinFont, latinBold],
          ),
          build: (ctx) => pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text('LA BELLA By El Pedri — وصل توصيل #${order.id ?? ''}', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF5A1846))),
                pw.SizedBox(height: 8),
                pw.Text('الزبون: ${order.customerName}  |  الهاتف: ${order.phone}'),
                pw.Text('الولاية: ${order.wilaya}  |  الشركة: ${order.courierName.isEmpty ? "-" : order.courierName}'),
                if (order.trackingCode.isNotEmpty) pw.Text('رقم التتبع: ${order.trackingCode}'),
                pw.SizedBox(height: 10),
                ...order.items.map((i) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('${i.productName ?? 'منتج'} × ${i.quantity}'),
                      pw.Text('${i.lineTotal.toStringAsFixed(0)} DA'),
                    ],
                  ),
                )),
                pw.Divider(),
                pw.Text('مجموع المنتجات: ${productsSubtotal.toStringAsFixed(0)} DA'),
                pw.Text('التوصيل: ${order.freeDelivery ? "مجاني" : "${order.deliveryFee.toStringAsFixed(0)} DA"}'),
                if (order.discountAmount > 0) pw.Text('التخفيض: -${order.discountAmount.toStringAsFixed(0)} DA'),
                pw.SizedBox(height: 6),
                pw.Text('المجموع الإجمالي: ${order.totalAmount.toStringAsFixed(0)} DA', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF5A1846))),
              ],
            ),
          ),
        ),
      );
    }

    final bytes = await pdf.save();
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: 'la_bella_batch_slips.pdf',
    );
  }

}
