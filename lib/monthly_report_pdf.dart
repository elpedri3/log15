import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'fb_sales_database.dart';
import 'fb_sales_models.dart';

class MonthlyReportPdf {
  static Future<void> shareMonthlyReport({
    required ProfitSummary summary,
    required List<WilayaStat> wilayas,
    required List<ProductPerformanceStat> products,
    required String periodLabel,
  }) async {
    final arabicFont = await PdfGoogleFonts.notoSansArabicRegular();
    final arabicBold = await PdfGoogleFonts.notoSansArabicBold();
    final latinFont = await PdfGoogleFonts.robotoRegular();
    final latinBold = await PdfGoogleFonts.robotoBold();

    final pdf = pw.Document();
    final store = await FbSalesDatabase.instance.getStoreSettings();
    final storeName = store['store_name'] ?? 'LA BELLA By El Pedri';

    final topProducts = products.take(5).toList();
    final topWilayas = wilayas.take(5).toList();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(26),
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
              pw.Container(
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFF5A1846),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      '$storeName — التقرير المالي ($periodLabel)',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'تاريخ الإصدار: ${DateTime.now().toString().substring(0, 16)}',
                      style: const pw.TextStyle(color: PdfColors.white, fontSize: 10),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
              pw.Text('1. الملخص المالي', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              _row('صافي الفائدة / Bénéfice net:', '${summary.netProfit.toStringAsFixed(0)} DA', bold: true),
              _row('مبيعات الطلبيات المسلّمة (${summary.deliveredCount}):', '${summary.deliveredSales.toStringAsFixed(0)} DA'),
              _row('الكاش المحصّل فعلياً:', '${summary.collectedCash.toStringAsFixed(0)} DA'),
              _row('مبلغ معلق عند شركات التوصيل (COD):', '${summary.pendingCodCash.toStringAsFixed(0)} DA'),
              _row('تكلفة السلع المسلّمة:', '- ${summary.deliveredGoodsCost.toStringAsFixed(0)} DA'),
              _row('خسائر الروتور (${summary.retourCount} طلبيات):', '- ${summary.totalRetourCost.toStringAsFixed(0)} DA'),
              _row('المصاريف والإعلانات:', '- ${summary.totalExpenses.toStringAsFixed(0)} DA'),
              pw.SizedBox(height: 16),
              pw.Text('2. أفضل 5 منتجات ربحاً', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              if (topProducts.isEmpty)
                pw.Text('لا توجد بيانات منتجات لهذه الفترة.')
              else
                ...topProducts.map((p) => _row(
                      '${p.productName} (مباع: ${p.soldQty} | روتور: ${p.retourQty})',
                      'ربح: ${p.profit.toStringAsFixed(0)} DA',
                    )),
              pw.SizedBox(height: 16),
              pw.Text('3. أفضل 5 ولايات', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              if (topWilayas.isEmpty)
                pw.Text('لا توجد بيانات ولايات لهذه الفترة.')
              else
                ...topWilayas.map((w) => _row(
                      '${w.wilaya} (الكل: ${w.totalOrders} | مسلّم: ${w.deliveredCount})',
                      'روتور: ${w.retourRatePercent.toStringAsFixed(1)}%',
                    )),
            ],
          ),
        ),
      ),
    );

    final bytes = await pdf.save();
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: 'la_bella_monthly_report.pdf',
    );
  }

  static pw.Widget _row(String label, String val, {bool bold = false}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(child: pw.Text(label, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, fontSize: 10.5))),
          pw.Text(val, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5)),
        ],
      ),
    );
  }
}
