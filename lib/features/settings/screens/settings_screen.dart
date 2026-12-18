import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/localization/app_language.dart';
import '../../printer/screens/printer_settings_screen.dart';
import '../models/business_profile.dart';
import '../services/backup_service.dart';
import 'edit_business_profile_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isWorking = false;
  bool _isLoadingProfile = true;

  BusinessProfile _profile = const BusinessProfile();

  bool get _isUrdu => ref.read(appLanguageProvider).value == AppLanguage.urdu;

  String _text(String english, String urdu) {
    return _isUrdu ? urdu : english;
  }

  @override
  void initState() {
    super.initState();
    _loadBusinessProfile();
  }

  Future<void> _loadBusinessProfile() async {
    try {
      final profile = await BusinessProfile.load();

      if (!mounted) return;

      setState(() {
        _profile = profile;
        _isLoadingProfile = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() => _isLoadingProfile = false);

      _showMessage(
        _text(
          'Could not load business profile.',
          'کاروباری معلومات لوڈ نہیں ہو سکیں۔',
        ),
      );
    }
  }

  Future<void> _openEditProfile() async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const EditBusinessProfileScreen()),
    );

    if (updated == true) {
      await _loadBusinessProfile();
    }
  }

  Future<void> _openPrinterSettings() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PrinterSettingsScreen()));
  }

  String _fileName(DateTime date) {
    final year = date.year.toString();
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    final second = date.second.toString().padLeft(2, '0');

    return 'chakki_flow_backup_$year$month$day-$hour$minute$second.json';
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // LANGUAGE

  Widget _buildLanguageCard(AppLanguage currentLanguage) {
    final isUrdu = currentLanguage == AppLanguage.urdu;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.language, size: 26),
                const SizedBox(width: 10),
                Text(
                  _text('App Language', 'ایپ کی زبان'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _text(
                'Choose the language used throughout the app.',
                'پوری ایپ کے لیے اپنی پسند کی زبان منتخب کریں۔',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: isUrdu
                      ? OutlinedButton.icon(
                          onPressed: () => _changeLanguage(AppLanguage.english),
                          icon: const Icon(Icons.language),
                          label: const Text('English'),
                        )
                      : FilledButton.icon(
                          onPressed: () => _changeLanguage(AppLanguage.english),
                          icon: const Icon(Icons.check),
                          label: const Text('English'),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: isUrdu
                      ? FilledButton.icon(
                          onPressed: () => _changeLanguage(AppLanguage.urdu),
                          icon: const Icon(Icons.check),
                          label: const Text('اردو'),
                        )
                      : OutlinedButton.icon(
                          onPressed: () => _changeLanguage(AppLanguage.urdu),
                          icon: const Icon(Icons.language),
                          label: const Text('اردو'),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeLanguage(AppLanguage language) async {
    await ref.read(appLanguageProvider.notifier).setLanguage(language);
  }

  // PRINTER SETTINGS

  Widget _buildPrinterCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.print_outlined, size: 26),
                const SizedBox(width: 10),
                Text(
                  _text('Printer Settings', 'پرنٹر کی ترتیبات'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _text(
                'Connect and configure Bluetooth, USB, Wi-Fi or Ethernet thermal printers. Select paper size and automatic printing preferences.',
                'بلوٹوتھ، USB، وائی فائی یا ایتھرنیٹ تھرمل پرنٹر منسلک اور ترتیب دیں۔ کاغذ کا سائز اور خودکار پرنٹنگ کی ترتیبات منتخب کریں۔',
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _openPrinterSettings,
                icon: const Icon(Icons.settings),
                label: Text(_text('Configure Printer', 'پرنٹر ترتیب دیں')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // CREATE BACKUP

  Future<void> _createBackup() async {
    if (_isWorking) return;

    setState(() => _isWorking = true);

    try {
      final database = ref.read(appDatabaseProvider);

      final jsonContent = await BackupService.createBackup(database);
      final filename = _fileName(DateTime.now());

      final bytes = Uint8List.fromList(utf8.encode(jsonContent));

      await SharePlus.instance.share(
        ShareParams(
          title: _text(
            'ChakkiFlow Database Backup',
            'ChakkiFlow ڈیٹا بیس بیک اپ',
          ),
          files: [XFile.fromData(bytes, mimeType: 'application/json')],
          fileNameOverrides: [filename],
        ),
      );

      _showMessage(
        _text(
          'Backup file prepared successfully.',
          'بیک اپ فائل کامیابی سے تیار ہو گئی۔',
        ),
      );
    } catch (_) {
      _showMessage(
        _text(
          'Could not create backup. Please try again.',
          'بیک اپ تیار نہیں ہو سکا۔ براہ کرم دوبارہ کوشش کریں۔',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isWorking = false);
      }
    }
  }

  // RESTORE BACKUP

  Future<void> _restoreBackup() async {
    if (_isWorking) return;

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (files.isEmpty) return;

      final file = files.single;
      final bytes = await file.readAsBytes();

      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(_text('Restore Backup?', 'بیک اپ بحال کریں؟')),
            content: Text(
              _text(
                'You selected "${file.name}".\n\n'
                    'Restoring this backup will replace all existing '
                    'products, customers, orders, and payment records '
                    'with the data in this file.\n\n'
                    'This action cannot be undone. Continue?',
                'آپ نے "${file.name}" منتخب کی ہے۔\n\n'
                    'اس بیک اپ کو بحال کرنے سے موجودہ تمام مصنوعات، '
                    'گاہکوں، آرڈرز اور ادائیگیوں کا ڈیٹا اس فائل کے '
                    'ڈیٹا سے تبدیل ہو جائے گا۔\n\n'
                    'یہ عمل واپس نہیں کیا جا سکتا۔ کیا آپ جاری رکھنا چاہتے ہیں؟',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(_text('Cancel', 'منسوخ کریں')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(_text('Restore', 'بحال کریں')),
              ),
            ],
          );
        },
      );

      if (!mounted || confirmed != true) return;

      setState(() => _isWorking = true);

      final jsonContent = utf8.decode(bytes);
      final database = ref.read(appDatabaseProvider);

      await BackupService.restoreBackup(database, jsonContent);

      ref.invalidate(appDatabaseProvider);

      if (!mounted) return;

      _showMessage(
        _text(
          'Backup restored successfully.',
          'بیک اپ کامیابی سے بحال ہو گیا۔',
        ),
      );
    } catch (_) {
      if (!mounted) return;

      _showMessage(
        _text(
          'Could not restore backup. Please check the file and try again.',
          'بیک اپ بحال نہیں ہو سکا۔ براہ کرم فائل چیک کریں اور دوبارہ کوشش کریں۔',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isWorking = false);
      }
    }
  }

  // BUSINESS PROFILE CARD

  Widget _buildBusinessProfileCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.store_outlined, size: 26),
                const SizedBox(width: 10),
                Text(
                  _text('Business Profile', 'کاروباری معلومات'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_isLoadingProfile)
              const Center(child: CircularProgressIndicator())
            else ...[
              Text(
                _profile.businessName.isEmpty
                    ? _text(
                        'Business name not added',
                        'کاروبار کا نام شامل نہیں کیا گیا',
                      )
                    : _profile.businessName,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              if (_profile.phoneNumber.isNotEmpty)
                _profileInfoRow(Icons.phone_outlined, _profile.phoneNumber),
              if (_profile.address.isNotEmpty)
                _profileInfoRow(Icons.location_on_outlined, _profile.address),
              if (_profile.phoneNumber.isEmpty && _profile.address.isEmpty)
                Text(
                  _text(
                    'No additional business information added.',
                    'کاروبار کی اضافی معلومات شامل نہیں کی گئیں۔',
                  ),
                  style: const TextStyle(color: Colors.grey),
                ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isLoadingProfile ? null : _openEditProfile,
                icon: const Icon(Icons.edit_outlined),
                label: Text(
                  _text('Edit Business Profile', 'کاروباری معلومات تبدیل کریں'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileInfoRow(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: Colors.grey),
          const SizedBox(width: 10),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  // BACKUP AND RESTORE CARD

  Widget _buildBackupCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.backup_outlined, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _text('Data Backup & Restore', 'ڈیٹا بیک اپ اور بحالی'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _text(
                'Create a backup of your business data or restore your records from an existing backup.',
                'اپنے کاروبار کے ڈیٹا کا بیک اپ بنائیں یا پہلے سے موجود بیک اپ سے اپنا ریکارڈ بحال کریں۔',
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isWorking ? null : _createBackup,
                icon: const Icon(Icons.download),
                label: Text(_text('Create Backup', 'بیک اپ بنائیں')),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isWorking ? null : _restoreBackup,
                icon: const Icon(Icons.restore),
                label: Text(_text('Restore Backup', 'بیک اپ بحال کریں')),
              ),
            ),
            if (_isWorking) ...[
              const SizedBox(height: 20),
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 8),
              Center(
                child: Text(_text('Please wait...', 'براہ کرم انتظار کریں...')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // IMPORTANT INFORMATION CARD

  Widget _buildImportantInformationCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.info_outline),
                const SizedBox(width: 10),
                Text(
                  _text('Important Information', 'اہم معلومات'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _text(
                '• Keep backup files in a safe location.\n'
                    '• Create backups regularly.\n'
                    '• Restoring a backup replaces the existing database.\n'
                    '• Only use valid ChakkiFlow JSON backup files.',
                '• بیک اپ فائلوں کو محفوظ جگہ پر رکھیں۔\n'
                    '• باقاعدگی سے بیک اپ بنائیں۔\n'
                    '• بیک اپ بحال کرنے سے موجودہ ڈیٹا تبدیل ہو جاتا ہے۔\n'
                    '• صرف درست ChakkiFlow JSON بیک اپ فائلیں استعمال کریں۔',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // UI

  @override
  Widget build(BuildContext context) {
    final languageState = ref.watch(appLanguageProvider);
    final currentLanguage = languageState.value ?? AppLanguage.english;

    return Scaffold(
      appBar: AppBar(title: Text(_text('Settings', 'ترتیبات'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildLanguageCard(currentLanguage),
          const SizedBox(height: 16),
          _buildBusinessProfileCard(),
          const SizedBox(height: 16),
          _buildPrinterCard(),
          const SizedBox(height: 16),
          _buildBackupCard(),
          const SizedBox(height: 16),
          _buildImportantInformationCard(),
        ],
      ),
    );
  }
}
