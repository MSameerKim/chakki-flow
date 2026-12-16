import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:csv/csv.dart' as csv;
import 'package:excel/excel.dart' hide TextSpan;
import 'package:flutter/painting.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

class ReportExportService {
  static String _formatMoney(int paisa, bool isUrdu) {
    final amount = (paisa / 100).toStringAsFixed(2);
    return isUrdu ? 'روپے $amount' : 'Rs. $amount';
  }

  static String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  static String _fileDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '${date.year}$month$day';
  }

  static String _t(bool isUrdu, String english, String urdu) {
    return isUrdu ? urdu : english;
  }

  static List<List<String>> _reportRows({
    required bool isUrdu,
    required DateTime startDate,
    required DateTime endDate,
    required int totalOrders,
    required int processingCharges,
    required int paymentsReceived,
    required int currentOutstanding,
    required int grainWeight,
    required int deliveredOrders,
    required int receivedOrders,
    required int processingOrders,
    required int readyOrders,
  }) {
    return [
      [_t(isUrdu, 'CHAKKIFLOW BUSINESS REPORT', 'چکی فلو کاروباری رپورٹ')],
      [
        _t(isUrdu, 'Report Period', 'رپورٹ کا عرصہ'),
        '${_formatDate(startDate)} - ${_formatDate(endDate)}',
      ],
      [],
      [_t(isUrdu, 'FINANCIAL SUMMARY', 'مالی خلاصہ')],
      [
        _t(isUrdu, 'Processing Charges', 'پروسیسنگ چارجز'),
        _formatMoney(processingCharges, isUrdu),
      ],
      [
        _t(isUrdu, 'Payments Received', 'وصول شدہ ادائیگیاں'),
        _formatMoney(paymentsReceived, isUrdu),
      ],
      [
        _t(isUrdu, 'Current Outstanding', 'موجودہ بقایا رقم'),
        _formatMoney(currentOutstanding, isUrdu),
      ],
      [],
      [_t(isUrdu, 'BUSINESS ACTIVITY', 'کاروباری سرگرمیاں')],
      [_t(isUrdu, 'Total Orders', 'کل آرڈرز'), totalOrders.toString()],
      [
        _t(isUrdu, 'Grain Received (kg)', 'موصول شدہ اناج (کلوگرام)'),
        (grainWeight / 1000).toStringAsFixed(2),
      ],
      [
        _t(isUrdu, 'Delivered Orders', 'ڈیلیور کیے گئے آرڈرز'),
        deliveredOrders.toString(),
      ],
      [],
      [_t(isUrdu, 'ORDER STATUS', 'آرڈرز کی صورتحال')],
      [_t(isUrdu, 'Received', 'موصول شدہ'), receivedOrders.toString()],
      [_t(isUrdu, 'Processing', 'زیرِ عمل'), processingOrders.toString()],
      [_t(isUrdu, 'Ready', 'تیار'), readyOrders.toString()],
      [_t(isUrdu, 'Delivered', 'ڈیلیور شدہ'), deliveredOrders.toString()],
      [],
      [
        _t(isUrdu, 'Note', 'نوٹ'),
        _t(
          isUrdu,
          'Outstanding is the current balance across all orders.',
          'بقایا رقم تمام آرڈرز کی موجودہ باقی رقم کو ظاہر کرتی ہے۔',
        ),
      ],
      [
        _t(isUrdu, 'Payment Date', 'ادائیگی کی تاریخ'),
        _t(
          isUrdu,
          'Payments received are counted by their actual payment date.',
          'وصول شدہ ادائیگیاں ان کی اصل وصولی کی تاریخ کے مطابق شمار ہوتی ہیں۔',
        ),
      ],
    ];
  }

  /// Renders properly shaped Urdu text into a PNG image.
  ///
  /// Flutter's TextPainter handles Urdu character shaping and RTL layout.
  /// The returned width is scaled for use inside the PDF.
  static Future<(Uint8List, double)> _renderUrduText(
    String text, {
    double fontSize = 22,
    double maxWidth = 500,
  }) async {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: const Color(0xFF173D2D),
          fontFamily: 'NotoNaskhArabic',
          fontSize: fontSize,
        ),
      ),
      textDirection: ui.TextDirection.rtl,
      textAlign: TextAlign.right,
    );

    painter.layout(maxWidth: maxWidth);

    const pixelRatio = 2.0;

    final logicalWidth = painter.width;
    final logicalHeight = painter.height + 6;

    final imageWidth = (logicalWidth * pixelRatio).ceil().clamp(1, 4096);
    final imageHeight = (logicalHeight * pixelRatio).ceil().clamp(1, 4096);

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);

    canvas.scale(pixelRatio, pixelRatio);
    painter.paint(canvas, const ui.Offset(0, 3));

    final picture = recorder.endRecording();
    final image = await picture.toImage(imageWidth, imageHeight);

    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

    painter.dispose();
    picture.dispose();
    image.dispose();

    if (byteData == null) {
      throw StateError('Could not render Urdu text.');
    }

    return (byteData.buffer.asUint8List(), logicalWidth / pixelRatio);
  }

  static Future<pw.Widget> _pdfText(
    String text, {
    required bool isUrdu,
    double fontSize = 12,
    double maxWidth = 500,
  }) async {
    if (!isUrdu) {
      return pw.Text(text, style: pw.TextStyle(fontSize: fontSize));
    }

    if (text.isEmpty) {
      return pw.SizedBox(height: 4);
    }

    final rendered = await _renderUrduText(
      text,
      fontSize: fontSize * 2,
      maxWidth: maxWidth,
    );

    return pw.Image(
      pw.MemoryImage(rendered.$1),
      width: rendered.$2,
      fit: pw.BoxFit.contain,
    );
  }

  static Future<void> exportPdf({
    required bool isUrdu,
    required DateTime startDate,
    required DateTime endDate,
    required int totalOrders,
    required int processingCharges,
    required int paymentsReceived,
    required int currentOutstanding,
    required int grainWeight,
    required int deliveredOrders,
    required int receivedOrders,
    required int processingOrders,
    required int readyOrders,
  }) async {
    final rows = _reportRows(
      isUrdu: isUrdu,
      startDate: startDate,
      endDate: endDate,
      totalOrders: totalOrders,
      processingCharges: processingCharges,
      paymentsReceived: paymentsReceived,
      currentOutstanding: currentOutstanding,
      grainWeight: grainWeight,
      deliveredOrders: deliveredOrders,
      receivedOrders: receivedOrders,
      processingOrders: processingOrders,
      readyOrders: readyOrders,
    );

    final document = pw.Document();

    final title = await _pdfText('ChakkiFlow', isUrdu: isUrdu, fontSize: 24);

    final subtitle = await _pdfText(
      _t(isUrdu, 'Business Report', 'کاروباری رپورٹ'),
      isUrdu: isUrdu,
      fontSize: 17,
    );

    final period = await _pdfText(
      '${_t(isUrdu, 'Period', 'عرصہ')}: '
      '${_formatDate(startDate)} - ${_formatDate(endDate)}',
      isUrdu: isUrdu,
    );

    final tableRows = <List<pw.Widget>>[];

    for (final row in rows.skip(3)) {
      final label = row.isNotEmpty ? row[0] : '';
      final value = row.length > 1 ? row[1] : '';

      tableRows.add([
        await _pdfText(label, isUrdu: isUrdu),
        await _pdfText(value, isUrdu: isUrdu),
      ]);
    }

    final descriptionHeader = await _pdfText(
      _t(isUrdu, 'Description', 'تفصیل'),
      isUrdu: isUrdu,
    );

    final valueHeader = await _pdfText(
      _t(isUrdu, 'Value', 'رقم / تعداد'),
      isUrdu: isUrdu,
    );

    final generatedBy = await _pdfText(
      _t(isUrdu, 'Generated by ChakkiFlow', 'چکی فلو کے ذریعے تیار کردہ'),
      isUrdu: isUrdu,
      fontSize: 10,
    );

    document.addPage(
      pw.MultiPage(
        build: (context) => [
          title,
          pw.SizedBox(height: 6),
          subtitle,
          pw.SizedBox(height: 8),
          period,
          pw.SizedBox(height: 20),
          pw.TableHelper.fromTextArray(
            headers: [descriptionHeader, valueHeader],
            data: tableRows,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellPadding: const pw.EdgeInsets.all(7),
          ),
          pw.SizedBox(height: 20),
          generatedBy,
        ],
      ),
    );

    final bytes = await document.save();

    await SharePlus.instance.share(
      ShareParams(
        title: _t(
          isUrdu,
          'ChakkiFlow Business Report',
          'چکی فلو کاروباری رپورٹ',
        ),
        files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
        fileNameOverrides: [
          'ChakkiFlow_Report_${_fileDate(startDate)}_${_fileDate(endDate)}.pdf',
        ],
      ),
    );
  }

  static Future<void> exportExcel({
    required bool isUrdu,
    required DateTime startDate,
    required DateTime endDate,
    required int totalOrders,
    required int processingCharges,
    required int paymentsReceived,
    required int currentOutstanding,
    required int grainWeight,
    required int deliveredOrders,
    required int receivedOrders,
    required int processingOrders,
    required int readyOrders,
  }) async {
    final rows = _reportRows(
      isUrdu: isUrdu,
      startDate: startDate,
      endDate: endDate,
      totalOrders: totalOrders,
      processingCharges: processingCharges,
      paymentsReceived: paymentsReceived,
      currentOutstanding: currentOutstanding,
      grainWeight: grainWeight,
      deliveredOrders: deliveredOrders,
      receivedOrders: receivedOrders,
      processingOrders: processingOrders,
      readyOrders: readyOrders,
    );

    final workbook = Excel.createExcel();

    final sheetName = _t(isUrdu, 'Business Report', 'کاروباری رپورٹ');

    final sheet = workbook[sheetName];

    for (final row in rows) {
      sheet.appendRow(row.map((value) => TextCellValue(value)).toList());
    }

    final bytes = workbook.encode();

    if (bytes == null) {
      throw StateError('Could not generate Excel report.');
    }

    await SharePlus.instance.share(
      ShareParams(
        title: _t(isUrdu, 'ChakkiFlow Excel Report', 'چکی فلو ایکسل رپورٹ'),
        files: [
          XFile.fromData(
            Uint8List.fromList(bytes),
            mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          ),
        ],
        fileNameOverrides: [
          'ChakkiFlow_Report_${_fileDate(startDate)}_${_fileDate(endDate)}.xlsx',
        ],
      ),
    );
  }

  static Future<void> exportCsv({
    required bool isUrdu,
    required DateTime startDate,
    required DateTime endDate,
    required int totalOrders,
    required int processingCharges,
    required int paymentsReceived,
    required int currentOutstanding,
    required int grainWeight,
    required int deliveredOrders,
    required int receivedOrders,
    required int processingOrders,
    required int readyOrders,
  }) async {
    final rows = _reportRows(
      isUrdu: isUrdu,
      startDate: startDate,
      endDate: endDate,
      totalOrders: totalOrders,
      processingCharges: processingCharges,
      paymentsReceived: paymentsReceived,
      currentOutstanding: currentOutstanding,
      grainWeight: grainWeight,
      deliveredOrders: deliveredOrders,
      receivedOrders: receivedOrders,
      processingOrders: processingOrders,
      readyOrders: readyOrders,
    );

    final csvContent = csv.Csv().encode(rows);
    final bytes = utf8.encode('\uFEFF$csvContent');

    await SharePlus.instance.share(
      ShareParams(
        title: _t(isUrdu, 'ChakkiFlow CSV Report', 'چکی فلو سی ایس وی رپورٹ'),
        files: [XFile.fromData(bytes, mimeType: 'text/csv')],
        fileNameOverrides: [
          'ChakkiFlow_Report_${_fileDate(startDate)}_${_fileDate(endDate)}.csv',
        ],
      ),
    );
  }
}
