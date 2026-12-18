import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:posprinter_usb_android/posprinter_usb_android.dart';

import '../models/printer_settings.dart';
import '../services/printer_service.dart';

class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  State<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen> {
  PrinterSettings _settings = const PrinterSettings();

  bool _loading = true;
  bool _working = false;
  bool _connected = false;

  List<BtcDevice> _bluetoothDevices = [];
  List<PrinterDevice> _usbDevices = [];
  List<PrinterDevice> _networkDevices = [];

  final _networkAddressController = TextEditingController();
  final _networkPortController = TextEditingController(text: '9100');

  String _message = '';

  bool get _isUrdu => Localizations.localeOf(context).languageCode == 'ur';

  String _text(String english, String urdu) => _isUrdu ? urdu : english;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _networkAddressController.dispose();
    _networkPortController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final settings = await PrinterSettings.load();

    if (!mounted) return;

    setState(() {
      _settings = settings;
      _networkAddressController.text = settings.networkAddress ?? '';
      _networkPortController.text = settings.networkPort.toString();
      _loading = false;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;

    setState(() => _message = message);

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveSettings() async {
    final address = _networkAddressController.text.trim();
    final port = int.tryParse(_networkPortController.text.trim());

    if (_settings.connectionType == PrinterConnectionType.network) {
      if (address.isEmpty) {
        _showMessage(
          _text(
            'Enter the printer IP address.',
            'پرنٹر کا IP ایڈریس درج کریں۔',
          ),
        );
        return;
      }

      if (port == null || port < 1 || port > 65535) {
        _showMessage(
          _text('Enter a valid network port.', 'درست نیٹ ورک پورٹ درج کریں۔'),
        );
        return;
      }
    }

    final updated = _settings.copyWith(
      networkAddress: address,
      networkPort: port ?? 9100,
    );

    await updated.save();

    if (!mounted) return;

    setState(() => _settings = updated);

    _showMessage(
      _text('Printer settings saved.', 'پرنٹر کی ترتیبات محفوظ ہو گئیں۔'),
    );
  }

  Future<void> _scanBluetooth() async {
    setState(() {
      _working = true;
      _message = '';
    });

    try {
      final devices = await PrinterService.instance.scanBluetoothDevices();

      if (!mounted) return;

      setState(() => _bluetoothDevices = devices);

      _showMessage(
        _text(
          '${devices.length} Bluetooth devices found.',
          '${devices.length} بلوٹوتھ ڈیوائسز ملیں۔',
        ),
      );
    } catch (error) {
      _showMessage(
        _text(
          'Bluetooth scan failed: $error',
          'بلوٹوتھ اسکین ناکام ہو گیا: $error',
        ),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _loadPairedBluetooth() async {
    setState(() => _working = true);

    try {
      final devices = await PrinterService.instance.getPairedBluetoothDevices();

      if (!mounted) return;

      setState(() => _bluetoothDevices = devices);

      _showMessage(
        _text(
          '${devices.length} paired devices found.',
          '${devices.length} پیئر شدہ ڈیوائسز ملیں۔',
        ),
      );
    } catch (error) {
      _showMessage('$error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _scanUsb() async {
    setState(() => _working = true);

    try {
      final devices = await PrinterService.instance.discoverUsbPrinters();

      if (!mounted) return;

      setState(() => _usbDevices = devices);

      _showMessage(
        _text(
          '${devices.length} USB printers found.',
          '${devices.length} USB پرنٹرز ملے۔',
        ),
      );
    } catch (error) {
      _showMessage('$error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _scanNetwork() async {
    setState(() => _working = true);

    try {
      final devices = await PrinterService.instance.discoverNetworkPrinters();

      if (!mounted) return;

      setState(() => _networkDevices = devices);

      _showMessage(
        _text(
          '${devices.length} network printers found.',
          '${devices.length} نیٹ ورک پرنٹرز ملے۔',
        ),
      );
    } catch (error) {
      _showMessage('$error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _selectBluetoothDevice(BtcDevice device) async {
    setState(() {
      _settings = _settings.copyWith(
        bluetoothAddress: device.address,
        bluetoothName: device.displayName,
      );
    });

    await _saveSettings();
  }

  Future<void> _selectUsbDevice(PrinterDevice device) async {
    setState(() {
      _settings = _settings.copyWith(
        usbName: device.name,
        usbVendorId: int.tryParse(device.vendorId ?? ''),
        usbProductId: int.tryParse(device.productId ?? ''),
      );
    });

    await _saveSettings();
  }

  Future<void> _selectNetworkDevice(PrinterDevice device) async {
    final address = device.address;

    if (address == null || address.isEmpty) return;

    _networkAddressController.text = address;

    setState(() {
      _settings = _settings.copyWith(networkAddress: address);
    });

    await _saveSettings();
  }

  Future<void> _connectPrinter() async {
    setState(() => _working = true);

    try {
      await _saveSettings();

      switch (_settings.connectionType) {
        case PrinterConnectionType.bluetooth:
          final address = _settings.bluetoothAddress;

          if (address == null || address.isEmpty) {
            throw StateError('Select a Bluetooth printer first.');
          }

          await PrinterService.instance.connectBluetooth(address: address);
          break;

        case PrinterConnectionType.usb:
          if (_settings.usbName == null) {
            throw StateError('Select a USB printer first.');
          }

          await PrinterService.instance.connectUsb(
            name: _settings.usbName,
            vendorId: _settings.usbVendorId,
            productId: _settings.usbProductId,
          );
          break;

        case PrinterConnectionType.network:
          final address = _networkAddressController.text.trim();
          final port = int.tryParse(_networkPortController.text.trim());

          if (address.isEmpty || port == null) {
            throw StateError('Enter a valid network address and port.');
          }

          await PrinterService.instance.connectNetwork(
            ipAddress: address,
            port: port,
          );
          break;
      }

      if (!mounted) return;

      setState(() => _connected = true);

      _showMessage(
        _text(
          'Printer connected successfully.',
          'پرنٹر کامیابی سے منسلک ہو گیا۔',
        ),
      );
    } catch (error) {
      _showMessage(
        _text('Connection failed: $error', 'کنکشن ناکام ہو گیا: $error'),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _disconnectPrinter() async {
    setState(() => _working = true);

    try {
      await PrinterService.instance.disconnect();

      if (!mounted) return;

      setState(() => _connected = false);

      _showMessage(_text('Printer disconnected.', 'پرنٹر منقطع ہو گیا۔'));
    } catch (error) {
      _showMessage('$error');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _testPrint() async {
    setState(() => _working = true);

    try {
      // Basic ESC/POS test. Receipt formatting will be implemented separately.
      final bytes = <int>[
        0x1B, 0x40, // Initialize
        0x1B, 0x61, 0x01, // Center alignment
        ...'CHAKKIFLOW'.codeUnits,
        0x0A,
        ...'PRINTER TEST'.codeUnits,
        0x0A,
        0x0A,
        0x1B, 0x61, 0x00, // Left alignment
        ...'Printer connection successful.'.codeUnits,
        0x0A,
        0x0A,
        0x0A,
      ];

      await PrinterService.instance.printBytes(bytes);

      _showMessage(
        _text('Test print sent successfully.', 'ٹیسٹ پرنٹ بھیج دیا گیا۔'),
      );
    } catch (error) {
      _showMessage(
        _text('Test print failed: $error', 'ٹیسٹ پرنٹ ناکام ہو گیا: $error'),
      );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 23),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectionTypeCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              _text('Connection Type', 'کنکشن کی قسم'),
              Icons.settings_input_component,
            ),
            DropdownButtonFormField<PrinterConnectionType>(
              initialValue: _settings.connectionType,
              decoration: InputDecoration(
                labelText: _text('Connection', 'کنکشن'),
                border: const OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem(
                  value: PrinterConnectionType.bluetooth,
                  child: Text(_text('Bluetooth', 'بلوٹوتھ')),
                ),
                DropdownMenuItem(
                  value: PrinterConnectionType.usb,
                  child: const Text('USB'),
                ),
                DropdownMenuItem(
                  value: PrinterConnectionType.network,
                  child: _textWidget(
                    'Wi-Fi / Ethernet',
                    'وائی فائی / ایتھرنیٹ',
                  ),
                ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _settings = _settings.copyWith(connectionType: value);
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _textWidget(String english, String urdu) => Text(_text(english, urdu));

  Widget _buildPaperWidthCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              _text('Paper Width', 'کاغذ کی چوڑائی'),
              Icons.receipt_long,
            ),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 58, label: Text('58 mm')),
                ButtonSegment(value: 80, label: Text('80 mm')),
              ],
              selected: {_settings.paperWidthMm},
              onSelectionChanged: (selection) {
                setState(() {
                  _settings = _settings.copyWith(paperWidthMm: selection.first);
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBluetoothCard() {
    final selected = _settings.bluetoothAddress;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              _text('Bluetooth Printer', 'بلوٹوتھ پرنٹر'),
              Icons.bluetooth,
            ),
            Text(
              selected == null
                  ? _text('No printer selected.', 'کوئی پرنٹر منتخب نہیں۔')
                  : '${_settings.bluetoothName ?? 'Bluetooth printer'}\n$selected',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _working ? null : _loadPairedBluetooth,
                  icon: const Icon(Icons.devices),
                  label: Text(_text('Paired Devices', 'پیئر شدہ ڈیوائسز')),
                ),
                FilledButton.icon(
                  onPressed: _working ? null : _scanBluetooth,
                  icon: const Icon(Icons.search),
                  label: Text(_text('Scan', 'اسکین کریں')),
                ),
              ],
            ),
            if (_bluetoothDevices.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue:
                    _bluetoothDevices.any((d) => d.address == selected)
                    ? selected
                    : null,
                decoration: InputDecoration(
                  labelText: _text('Select Printer', 'پرنٹر منتخب کریں'),
                  border: const OutlineInputBorder(),
                ),
                items: _bluetoothDevices.map((device) {
                  return DropdownMenuItem(
                    value: device.address,
                    child: Text(
                      '${device.displayName} (${device.address})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (address) {
                  if (address == null) return;
                  final device = _bluetoothDevices.firstWhere(
                    (d) => d.address == address,
                  );
                  _selectBluetoothDevice(device);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildUsbCard() {
    final selected = _settings.usbName;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(_text('USB Printer', 'USB پرنٹر'), Icons.usb),
            Text(
              selected ??
                  _text('No printer selected.', 'کوئی پرنٹر منتخب نہیں۔'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _working ? null : _scanUsb,
              icon: const Icon(Icons.search),
              label: Text(_text('Find USB Printers', 'USB پرنٹر تلاش کریں')),
            ),
            if (_usbDevices.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue:
                    _usbDevices.any(
                      (d) =>
                          '${d.vendorId}:${d.productId}' ==
                          '${_settings.usbVendorId}:${_settings.usbProductId}',
                    )
                    ? '${_settings.usbVendorId}:${_settings.usbProductId}'
                    : null,
                decoration: InputDecoration(
                  labelText: _text('Select Printer', 'پرنٹر منتخب کریں'),
                  border: const OutlineInputBorder(),
                ),
                items: _usbDevices.map((device) {
                  return DropdownMenuItem(
                    value: '${device.vendorId}:${device.productId}',
                    child: Text(
                      '${device.name} (${device.vendorId}:${device.productId})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (key) {
                  if (key == null) return;
                  final device = _usbDevices.firstWhere(
                    (d) => '${d.vendorId}:${d.productId}' == key,
                  );
                  _selectUsbDevice(device);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildNetworkCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              _text('Network Printer', 'نیٹ ورک پرنٹر'),
              Icons.wifi,
            ),
            TextField(
              controller: _networkAddressController,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: _text('Printer IP Address', 'پرنٹر کا IP ایڈریس'),
                hintText: '192.168.1.100',
                border: const OutlineInputBorder(),
              ),
              onChanged: (value) {
                _settings = _settings.copyWith(networkAddress: value.trim());
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _networkPortController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: _text('Port', 'پورٹ'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _working ? null : _scanNetwork,
              icon: const Icon(Icons.search),
              label: Text(
                _text('Search Network Printers', 'نیٹ ورک پرنٹر تلاش کریں'),
              ),
            ),
            if (_networkDevices.isNotEmpty) ...[
              const SizedBox(height: 12),
              ..._networkDevices.map((device) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.print_outlined),
                  title: Text(device.name),
                  subtitle: Text(device.address ?? ''),
                  trailing: IconButton(
                    icon: const Icon(Icons.check_circle_outline),
                    onPressed: () => _selectNetworkDevice(device),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAutomaticPrintingCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              _text('Automatic Printing', 'خودکار پرنٹنگ'),
              Icons.print,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                _text(
                  'Print order receipt automatically',
                  'آرڈر کی رسید خودکار پرنٹ کریں',
                ),
              ),
              value: _settings.autoPrintOrderReceipt,
              onChanged: (value) {
                setState(() {
                  _settings = _settings.copyWith(autoPrintOrderReceipt: value);
                });
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                _text(
                  'Print payment receipt automatically',
                  'ادائیگی کی رسید خودکار پرنٹ کریں',
                ),
              ),
              value: _settings.autoPrintPaymentReceipt,
              onChanged: (value) {
                setState(() {
                  _settings = _settings.copyWith(
                    autoPrintPaymentReceipt: value,
                  );
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectionActions() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  _connected ? Icons.check_circle : Icons.circle_outlined,
                  color: _connected ? Colors.green : Colors.grey,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _connected
                        ? _text('Connected', 'منسلک ہے')
                        : _text('Not connected', 'منسلک نہیں ہے'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _working ? null : _connectPrinter,
                icon: const Icon(Icons.link),
                label: Text(_text('Connect Printer', 'پرنٹر منسلک کریں')),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _working || !_connected ? null : _disconnectPrinter,
                icon: const Icon(Icons.link_off),
                label: Text(_text('Disconnect', 'منقطع کریں')),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _working || !_connected ? null : _testPrint,
                icon: const Icon(Icons.print),
                label: Text(_text('Test Print', 'ٹیسٹ پرنٹ')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_text('Printer Settings', 'پرنٹر کی ترتیبات')),
        actions: [
          IconButton(
            onPressed: _working ? null : _saveSettings,
            tooltip: _text('Save Settings', 'ترتیبات محفوظ کریں'),
            icon: const Icon(Icons.save),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildConnectionTypeCard(),
          const SizedBox(height: 12),
          _buildPaperWidthCard(),
          const SizedBox(height: 12),
          if (_settings.connectionType == PrinterConnectionType.bluetooth)
            _buildBluetoothCard(),
          if (_settings.connectionType == PrinterConnectionType.usb)
            _buildUsbCard(),
          if (_settings.connectionType == PrinterConnectionType.network)
            _buildNetworkCard(),
          const SizedBox(height: 12),
          _buildAutomaticPrintingCard(),
          const SizedBox(height: 12),
          _buildConnectionActions(),
          if (_working) ...[
            const SizedBox(height: 12),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_message, textAlign: TextAlign.center),
          ],
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _working ? null : _saveSettings,
              icon: const Icon(Icons.save),
              label: Text(_text('Save Settings', 'ترتیبات محفوظ کریں')),
            ),
          ),
        ],
      ),
    );
  }
}
