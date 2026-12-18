import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

enum PrinterConnectionType { bluetooth, usb, network }

class PrinterSettings {
  final PrinterConnectionType connectionType;
  final int paperWidthMm;

  final String? bluetoothAddress;
  final String? bluetoothName;

  final String? usbName;
  final int? usbVendorId;
  final int? usbProductId;

  final String? networkAddress;
  final int networkPort;

  final bool autoPrintOrderReceipt;
  final bool autoPrintPaymentReceipt;

  const PrinterSettings({
    this.connectionType = PrinterConnectionType.bluetooth,
    this.paperWidthMm = 58,
    this.bluetoothAddress,
    this.bluetoothName,
    this.usbName,
    this.usbVendorId,
    this.usbProductId,
    this.networkAddress,
    this.networkPort = 9100,
    this.autoPrintOrderReceipt = false,
    this.autoPrintPaymentReceipt = false,
  });

  static const String _storageKey = 'printer_settings';

  factory PrinterSettings.fromJson(Map<String, dynamic> json) {
    return PrinterSettings(
      connectionType: PrinterConnectionType.values.firstWhere(
        (value) => value.name == json['connectionType'],
        orElse: () => PrinterConnectionType.bluetooth,
      ),
      paperWidthMm: json['paperWidthMm'] as int? ?? 58,
      bluetoothAddress: json['bluetoothAddress'] as String?,
      bluetoothName: json['bluetoothName'] as String?,
      usbName: json['usbName'] as String?,
      usbVendorId: json['usbVendorId'] as int?,
      usbProductId: json['usbProductId'] as int?,
      networkAddress: json['networkAddress'] as String?,
      networkPort: json['networkPort'] as int? ?? 9100,
      autoPrintOrderReceipt: json['autoPrintOrderReceipt'] as bool? ?? false,
      autoPrintPaymentReceipt:
          json['autoPrintPaymentReceipt'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'connectionType': connectionType.name,
      'paperWidthMm': paperWidthMm,
      'bluetoothAddress': bluetoothAddress,
      'bluetoothName': bluetoothName,
      'usbName': usbName,
      'usbVendorId': usbVendorId,
      'usbProductId': usbProductId,
      'networkAddress': networkAddress,
      'networkPort': networkPort,
      'autoPrintOrderReceipt': autoPrintOrderReceipt,
      'autoPrintPaymentReceipt': autoPrintPaymentReceipt,
    };
  }

  static Future<PrinterSettings> load() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString(_storageKey);

    if (stored == null || stored.isEmpty) {
      return const PrinterSettings();
    }

    try {
      final decoded = jsonDecode(stored) as Map<String, dynamic>;
      return PrinterSettings.fromJson(decoded);
    } catch (_) {
      return const PrinterSettings();
    }
  }

  Future<void> save() async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.setString(_storageKey, jsonEncode(toJson()));
  }

  PrinterSettings copyWith({
    PrinterConnectionType? connectionType,
    int? paperWidthMm,
    String? bluetoothAddress,
    String? bluetoothName,
    String? usbName,
    int? usbVendorId,
    int? usbProductId,
    String? networkAddress,
    int? networkPort,
    bool? autoPrintOrderReceipt,
    bool? autoPrintPaymentReceipt,
  }) {
    return PrinterSettings(
      connectionType: connectionType ?? this.connectionType,
      paperWidthMm: paperWidthMm ?? this.paperWidthMm,
      bluetoothAddress: bluetoothAddress ?? this.bluetoothAddress,
      bluetoothName: bluetoothName ?? this.bluetoothName,
      usbName: usbName ?? this.usbName,
      usbVendorId: usbVendorId ?? this.usbVendorId,
      usbProductId: usbProductId ?? this.usbProductId,
      networkAddress: networkAddress ?? this.networkAddress,
      networkPort: networkPort ?? this.networkPort,
      autoPrintOrderReceipt:
          autoPrintOrderReceipt ?? this.autoPrintOrderReceipt,
      autoPrintPaymentReceipt:
          autoPrintPaymentReceipt ?? this.autoPrintPaymentReceipt,
    );
  }
}
