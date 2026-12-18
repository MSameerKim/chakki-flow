import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';
import 'package:posprinter_usb_android/posprinter_usb_android.dart';

import '../models/printer_settings.dart';

class PrinterService {
  PrinterService._();

  static final PrinterService instance = PrinterService._();

  final PrinterManager _printerManager = PrinterManager.instance;
  final FlutterClassicBluetooth _bluetooth = FlutterClassicBluetooth();

  BtcConnection? _bluetoothConnection;
  PrinterConnectionType? _connectedType;

  bool get isConnected {
    switch (_connectedType) {
      case PrinterConnectionType.bluetooth:
        return _bluetoothConnection?.isConnected ?? false;
      case PrinterConnectionType.usb:
      case PrinterConnectionType.network:
        return true;
      case null:
        return false;
    }
  }

  // ------------------------------------------------------------
  // BLUETOOTH DISCOVERY
  // ------------------------------------------------------------

  Future<List<BtcDevice>> getPairedBluetoothDevices() async {
    return _bluetooth.getPairedDevices();
  }

  Future<List<BtcDevice>> scanBluetoothDevices({
    Duration timeout = const Duration(seconds: 12),
  }) async {
    return _bluetooth.scan(timeout: timeout);
  }

  // ------------------------------------------------------------
  // USB DISCOVERY
  // ------------------------------------------------------------

  Future<List<PrinterDevice>> discoverUsbPrinters() async {
    if (!Platform.isAndroid) {
      throw UnsupportedError(
        'USB printer discovery is currently supported on Android only.',
      );
    }

    return _printerManager.discovery(type: PrinterType.usb).toList();
  }

  // ------------------------------------------------------------
  // NETWORK DISCOVERY
  // ------------------------------------------------------------

  Future<List<PrinterDevice>> discoverNetworkPrinters({
    String? ipAddress,
    int port = 9100,
  }) async {
    return _printerManager
        .discovery(
          type: PrinterType.network,
          model: TcpPrinterInput(ipAddress: ipAddress ?? '', port: port),
        )
        .toList();
  }

  // ------------------------------------------------------------
  // CONNECTION MANAGEMENT
  // ------------------------------------------------------------

  Future<void> connectBluetooth({
    required String address,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    await disconnect();

    final connection = await _bluetooth.connect(
      address: address,
      uuid: BtcUuid.spp,
      timeout: timeout,
    );

    if (!connection.isConnected) {
      await connection.close();
      connection.dispose();

      throw StateError('Could not establish Bluetooth connection.');
    }

    _bluetoothConnection = connection;
    _connectedType = PrinterConnectionType.bluetooth;
  }

  Future<void> connectUsb({
    required String? name,
    required int? vendorId,
    required int? productId,
  }) async {
    if (!Platform.isAndroid) {
      throw UnsupportedError(
        'USB printing is currently supported on Android only.',
      );
    }

    await disconnect();

    final connected = await _printerManager.connect(
      type: PrinterType.usb,
      model: UsbPrinterInput(
        name: name,
        vendorId: vendorId?.toString(),
        productId: productId?.toString(),
      ),
    );

    if (!connected) {
      throw StateError(
        'Could not connect to the USB printer. '
        'Check the USB connection and permissions.',
      );
    }

    _connectedType = PrinterConnectionType.usb;
  }

  Future<void> connectNetwork({
    required String ipAddress,
    int port = 9100,
  }) async {
    await disconnect();

    final connected = await _printerManager.connect(
      type: PrinterType.network,
      model: TcpPrinterInput(ipAddress: ipAddress, port: port),
    );

    if (!connected) {
      throw StateError(
        'Could not connect to the network printer. '
        'Check its IP address, port and network connection.',
      );
    }

    _connectedType = PrinterConnectionType.network;
  }

  // ------------------------------------------------------------
  // PRINTING
  // ------------------------------------------------------------

  Future<void> printBytes(List<int> bytes) async {
    if (bytes.isEmpty) {
      throw ArgumentError('Nothing to print.');
    }

    switch (_connectedType) {
      case PrinterConnectionType.bluetooth:
        final connection = _bluetoothConnection;

        if (connection == null || !connection.isConnected) {
          throw StateError('Bluetooth printer is not connected.');
        }

        await connection.output.add(Uint8List.fromList(bytes));
        break;

      case PrinterConnectionType.usb:
        final success = await _printerManager.send(
          type: PrinterType.usb,
          bytes: bytes,
        );

        if (!success) {
          throw StateError('USB printer failed to print.');
        }
        break;

      case PrinterConnectionType.network:
        final success = await _printerManager.send(
          type: PrinterType.network,
          bytes: bytes,
        );

        if (!success) {
          throw StateError('Network printer failed to print.');
        }
        break;

      case null:
        throw StateError('No printer is connected.');
    }
  }

  // ------------------------------------------------------------
  // DISCONNECT
  // ------------------------------------------------------------

  Future<void> disconnect() async {
    final previousType = _connectedType;

    _connectedType = null;

    if (previousType == null) return;

    switch (previousType) {
      case PrinterConnectionType.bluetooth:
        final connection = _bluetoothConnection;
        _bluetoothConnection = null;

        if (connection != null) {
          try {
            await connection.finish();
          } catch (_) {
            await connection.close();
          } finally {
            connection.dispose();
          }
        }
        break;

      case PrinterConnectionType.usb:
        await _printerManager.disconnect(type: PrinterType.usb);
        break;

      case PrinterConnectionType.network:
        await _printerManager.disconnect(type: PrinterType.network);
        break;
    }
  }
}
