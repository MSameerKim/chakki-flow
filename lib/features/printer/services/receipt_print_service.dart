import '../../../core/database/app_database.dart';
import '../../settings/models/business_profile.dart';
import '../models/printer_settings.dart';
import 'printer_service.dart';
import 'receipt_content_builder.dart';
import 'receipt_generator.dart';

class ReceiptPrintService {
  ReceiptPrintService._();

  static final ReceiptPrintService instance = ReceiptPrintService._();

  final PrinterService _printer = PrinterService.instance;

  Future<void> _connectUsingSettings(PrinterSettings settings) async {
    switch (settings.connectionType) {
      case PrinterConnectionType.bluetooth:
        final address = settings.bluetoothAddress;

        if (address == null || address.trim().isEmpty) {
          throw StateError(
            'No Bluetooth printer is selected. Configure one in Printer Settings.',
          );
        }

        await _printer.connectBluetooth(address: address);
        break;

      case PrinterConnectionType.usb:
        await _printer.connectUsb(
          name: settings.usbName,
          vendorId: settings.usbVendorId,
          productId: settings.usbProductId,
        );
        break;

      case PrinterConnectionType.network:
        final address = settings.networkAddress;

        if (address == null || address.trim().isEmpty) {
          throw StateError('No network printer address is configured.');
        }

        await _printer.connectNetwork(
          ipAddress: address,
          port: settings.networkPort,
        );
        break;
    }
  }

  Future<void> _print({
    required PrinterSettings settings,
    required List<ReceiptLine> lines,
  }) async {
    await _connectUsingSettings(settings);

    final bytes = await ReceiptGenerator.generate(
      lines: lines,
      paperWidthMm: settings.paperWidthMm,
    );

    await _printer.printBytes(bytes);
  }

  /// Prints an order receipt.
  ///
  /// Set [automatic] to true when calling after order creation.
  /// Automatic printing respects the saved auto-print preference.
  Future<bool> printOrderReceipt({
    required AppDatabase database,
    required int orderId,
    required bool isUrdu,
    bool automatic = false,
  }) async {
    final settings = await PrinterSettings.load();

    if (automatic && !settings.autoPrintOrderReceipt) {
      return false;
    }

    final order = await database.getOrderById(orderId);

    if (order == null) {
      throw StateError('Order not found.');
    }

    final items = await database.getOrderItems(orderId);

    if (items.isEmpty) {
      throw StateError('This order has no items to print.');
    }

    final totalPaid = await database.getTotalPaidInPaisa(orderId);
    final outstanding = await database.getOutstandingBalanceInPaisa(orderId);

    final businessProfile = await BusinessProfile.load();

    final lines = ReceiptContentBuilder.orderReceipt(
      order: order,
      items: items,
      businessProfile: businessProfile,
      totalPaidInPaisa: totalPaid,
      outstandingInPaisa: outstanding,
      isUrdu: isUrdu,
    );

    await _print(settings: settings, lines: lines);

    return true;
  }

  /// Prints a payment receipt.
  ///
  /// [paymentId] identifies the exact payment to print or reprint.
  /// Earlier payments are included when calculating the balance
  /// at the time this payment was recorded.
  Future<bool> printPaymentReceipt({
    required AppDatabase database,
    required int orderId,
    required int paymentId,
    required bool isUrdu,
    bool automatic = false,
  }) async {
    final settings = await PrinterSettings.load();

    if (automatic && !settings.autoPrintPaymentReceipt) {
      return false;
    }

    final order = await database.getOrderById(orderId);

    if (order == null) {
      throw StateError('Order not found.');
    }

    final payments = await database.getPaymentsForOrder(orderId);

    final paymentIndex = payments.indexWhere(
      (payment) => payment.id == paymentId,
    );

    if (paymentIndex == -1) {
      throw StateError('Payment not found.');
    }

    final payment = payments[paymentIndex];

    final previouslyPaid = payments
        .take(paymentIndex)
        .fold<int>(
          0,
          (total, previousPayment) => total + previousPayment.amountInPaisa,
        );

    final businessProfile = await BusinessProfile.load();

    final lines = ReceiptContentBuilder.paymentReceipt(
      order: order,
      payment: payment,
      businessProfile: businessProfile,
      previouslyPaidInPaisa: previouslyPaid,
      isUrdu: isUrdu,
    );

    await _print(settings: settings, lines: lines);

    return true;
  }
}
