import 'package:flutter/painting.dart';

import '../../../core/database/app_database.dart';
import '../../settings/models/business_profile.dart';
import '../services/receipt_generator.dart';

class ReceiptContentBuilder {
  ReceiptContentBuilder._();

  static String _money(int paisa) {
    return 'Rs. ${(paisa / 100).toStringAsFixed(2)}';
  }

  static String _weight(int grams) {
    return '${(grams / 1000).toStringAsFixed(2)} kg';
  }

  static String _date(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();

    return '$day/$month/$year';
  }

  static ReceiptLine _line(
    String english,
    String urdu, {
    required bool isUrdu,
    bool bold = false,
    double fontSize = 24,
    TextAlign alignment = TextAlign.left,
  }) {
    return ReceiptLine(
      text: isUrdu ? urdu : english,
      isUrdu: isUrdu,
      bold: bold,
      fontSize: fontSize,
      alignment: alignment,
    );
  }

  static ReceiptLine _separator() {
    return const ReceiptLine(
      text: '--------------------------------',
      fontSize: 18,
    );
  }

  static List<ReceiptLine> orderReceipt({
    required Order order,
    required List<OrderItem> items,
    required BusinessProfile businessProfile,
    required int totalPaidInPaisa,
    required int outstandingInPaisa,
    required bool isUrdu,
  }) {
    final lines = <ReceiptLine>[];

    final processingCharges = items.fold<int>(
      0,
      (total, item) => total + item.lineTotalInPaisa,
    );

    final totalGrainWeight = items.fold<int>(
      0,
      (total, item) => total + item.quantityGrams,
    );

    void add(
      String english,
      String urdu, {
      bool bold = false,
      double fontSize = 24,
      TextAlign alignment = TextAlign.left,
    }) {
      lines.add(
        _line(
          english,
          urdu,
          isUrdu: isUrdu,
          bold: bold,
          fontSize: fontSize,
          alignment: alignment,
        ),
      );
    }

    // Business header.
    if (businessProfile.businessName.trim().isNotEmpty) {
      add(
        businessProfile.businessName,
        businessProfile.businessName,
        bold: true,
        fontSize: 32,
        alignment: TextAlign.center,
      );
    }

    if (businessProfile.phoneNumber.trim().isNotEmpty) {
      add(
        'Phone: ${businessProfile.phoneNumber}',
        'فون: ${businessProfile.phoneNumber}',
        fontSize: 21,
        alignment: TextAlign.center,
      );
    }

    if (businessProfile.address.trim().isNotEmpty) {
      add(
        businessProfile.address,
        businessProfile.address,
        fontSize: 21,
        alignment: TextAlign.center,
      );
    }

    lines.add(_separator());

    add(
      'ORDER RECEIPT',
      'آرڈر رسید',
      bold: true,
      fontSize: 30,
      alignment: TextAlign.center,
    );

    lines.add(_separator());

    add(
      'Invoice: ${order.invoiceNumber}',
      'انوائس: ${order.invoiceNumber}',
      bold: true,
    );

    add('Date: ${_date(order.createdAt)}', 'تاریخ: ${_date(order.createdAt)}');

    final customerName = order.customerName?.trim();

    add(
      'Customer: ${customerName?.isNotEmpty == true ? customerName : 'Walk-in Customer'}',
      'گاہک: ${customerName?.isNotEmpty == true ? customerName : 'عام گاہک'}',
    );

    if (order.customerPhone?.trim().isNotEmpty == true) {
      add('Phone: ${order.customerPhone}', 'فون: ${order.customerPhone}');
    }

    lines.add(_separator());

    add('GRAIN DETAILS', 'اناج کی تفصیل', bold: true);

    for (final item in items) {
      add(item.productName, item.productName, bold: true);

      add(
        'Weight: ${_weight(item.quantityGrams)}',
        'وزن: ${_weight(item.quantityGrams)}',
      );

      add(
        'Rate: ${_money(item.priceInPaisa)} / ${_weight(item.pricingQuantityGrams)}',
        'ریٹ: ${_money(item.priceInPaisa)} / ${_weight(item.pricingQuantityGrams)}',
      );

      add(
        'Charge: ${_money(item.lineTotalInPaisa)}',
        'چارج: ${_money(item.lineTotalInPaisa)}',
      );
    }

    lines.add(_separator());

    add(
      'Total grain: ${_weight(totalGrainWeight)}',
      'کل اناج: ${_weight(totalGrainWeight)}',
      bold: true,
    );

    add(
      'Processing charges: ${_money(processingCharges)}',
      'پسائی کے چارجز: ${_money(processingCharges)}',
    );

    add(
      'Additional charges: ${_money(order.additionalChargesInPaisa)}',
      'اضافی چارجز: ${_money(order.additionalChargesInPaisa)}',
    );

    lines.add(_separator());

    add(
      'TOTAL: ${_money(order.totalInPaisa)}',
      'کل رقم: ${_money(order.totalInPaisa)}',
      bold: true,
      fontSize: 29,
    );

    add(
      'Paid: ${_money(totalPaidInPaisa)}',
      'وصول شدہ: ${_money(totalPaidInPaisa)}',
    );

    add(
      'Remaining: ${_money(outstandingInPaisa)}',
      'باقی رقم: ${_money(outstandingInPaisa)}',
      bold: true,
    );

    lines.add(_separator());

    add(
      'Status: ${order.processingStatus}',
      'حیثیت: ${_statusUrdu(order.processingStatus)}',
    );

    if (order.deliveredAt != null) {
      add(
        'Flour delivered: ${_weight(order.deliveredFlourWeightGrams ?? 0)}',
        'واپس کیا گیا آٹا: ${_weight(order.deliveredFlourWeightGrams ?? 0)}',
      );

      add(
        'Delivery date: ${_date(order.deliveredAt!)}',
        'ڈیلیوری کی تاریخ: ${_date(order.deliveredAt!)}',
      );
    }

    lines.add(_separator());

    add(
      'Thank you!',
      'شکریہ!',
      bold: true,
      fontSize: 28,
      alignment: TextAlign.center,
    );

    return lines;
  }

  static List<ReceiptLine> paymentReceipt({
    required Order order,
    required Payment payment,
    required BusinessProfile businessProfile,
    required int previouslyPaidInPaisa,
    required bool isUrdu,
  }) {
    final lines = <ReceiptLine>[];

    final totalPaidAfterPayment = previouslyPaidInPaisa + payment.amountInPaisa;

    final remainingBalance = order.totalInPaisa - totalPaidAfterPayment;

    void add(
      String english,
      String urdu, {
      bool bold = false,
      double fontSize = 24,
      TextAlign alignment = TextAlign.left,
    }) {
      lines.add(
        _line(
          english,
          urdu,
          isUrdu: isUrdu,
          bold: bold,
          fontSize: fontSize,
          alignment: alignment,
        ),
      );
    }

    if (businessProfile.businessName.trim().isNotEmpty) {
      add(
        businessProfile.businessName,
        businessProfile.businessName,
        bold: true,
        fontSize: 32,
        alignment: TextAlign.center,
      );
    }

    if (businessProfile.phoneNumber.trim().isNotEmpty) {
      add(
        'Phone: ${businessProfile.phoneNumber}',
        'فون: ${businessProfile.phoneNumber}',
        alignment: TextAlign.center,
        fontSize: 21,
      );
    }

    if (businessProfile.address.trim().isNotEmpty) {
      add(
        businessProfile.address,
        businessProfile.address,
        alignment: TextAlign.center,
        fontSize: 21,
      );
    }

    lines.add(_separator());

    add(
      'PAYMENT RECEIPT',
      'ادائیگی کی رسید',
      bold: true,
      fontSize: 30,
      alignment: TextAlign.center,
    );

    lines.add(_separator());

    add(
      'Invoice: ${order.invoiceNumber}',
      'انوائس: ${order.invoiceNumber}',
      bold: true,
    );

    add(
      'Customer: ${order.customerName?.trim().isNotEmpty == true ? order.customerName : 'Walk-in Customer'}',
      'گاہک: ${order.customerName?.trim().isNotEmpty == true ? order.customerName : 'عام گاہک'}',
    );

    add(
      'Payment date: ${_date(payment.paidAt)}',
      'ادائیگی کی تاریخ: ${_date(payment.paidAt)}',
    );

    lines.add(_separator());

    add('PAYMENT DETAILS', 'ادائیگی کی تفصیل', bold: true);

    add(
      'Received now: ${_money(payment.amountInPaisa)}',
      'اب وصول شدہ: ${_money(payment.amountInPaisa)}',
      bold: true,
      fontSize: 29,
    );

    add(
      'Previously paid: ${_money(previouslyPaidInPaisa)}',
      'پہلے وصول شدہ: ${_money(previouslyPaidInPaisa)}',
    );

    add(
      'Total paid: ${_money(totalPaidAfterPayment)}',
      'کل وصول شدہ: ${_money(totalPaidAfterPayment)}',
    );

    lines.add(_separator());

    add(
      'Order total: ${_money(order.totalInPaisa)}',
      'آرڈر کی کل رقم: ${_money(order.totalInPaisa)}',
    );

    add(
      'Remaining balance: ${_money(remainingBalance)}',
      'باقی رقم: ${_money(remainingBalance)}',
      bold: true,
    );

    if (payment.note?.trim().isNotEmpty == true) {
      lines.add(_separator());

      add('Note: ${payment.note}', 'نوٹ: ${payment.note}');
    }

    lines.add(_separator());

    add(
      'Thank you!',
      'شکریہ!',
      bold: true,
      fontSize: 28,
      alignment: TextAlign.center,
    );

    return lines;
  }

  static String _statusUrdu(String status) {
    switch (status.toLowerCase()) {
      case 'received':
        return 'وصول شدہ';
      case 'processing':
        return 'تیاری جاری ہے';
      case 'ready':
        return 'تیار';
      case 'delivered':
        return 'حوالے کر دیا گیا';
      default:
        return status;
    }
  }
}
