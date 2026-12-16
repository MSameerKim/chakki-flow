import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/database/database_provider.dart';
import '../services/backup_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isWorking = false;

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

  // ============================================================
  // CREATE BACKUP
  // ============================================================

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
          title: 'ChakkiFlow Database Backup',
          files: [XFile.fromData(bytes, mimeType: 'application/json')],
          fileNameOverrides: [filename],
        ),
      );

      _showMessage('Backup file prepared successfully.');
    } catch (error) {
      _showMessage('Could not create backup: $error');
    } finally {
      if (mounted) {
        setState(() => _isWorking = false);
      }
    }
  }

  // ============================================================
  // RESTORE BACKUP
  // ============================================================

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
            title: const Text('Restore Backup?'),
            content: Text(
              'You selected "${file.name}".\n\n'
              'Restoring this backup will replace all existing '
              'products, customers, orders, and payment records '
              'with the data in this file.\n\n'
              'This action cannot be undone. Continue?',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop(false);
                },
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop(true);
                },
                child: const Text('Restore'),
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

      _showMessage('Backup restored successfully.');
    } catch (error) {
      if (!mounted) return;

      _showMessage('Restore failed: $error');
    } finally {
      if (mounted) {
        setState(() => _isWorking = false);
      }
    }
  }

  // ============================================================
  // UI
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings | ترتیبات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.backup_outlined, size: 26),
                      SizedBox(width: 10),
                      Text(
                        'Data Backup & Restore',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Create a backup of your business data or '
                    'restore your records from an existing backup.',
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'اپنے کاروبار کا ڈیٹا محفوظ کریں یا پہلے سے '
                    'موجود بیک اپ بحال کریں۔',
                    textDirection: TextDirection.rtl,
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isWorking ? null : _createBackup,
                      icon: const Icon(Icons.download),
                      label: const Text('Create Backup'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isWorking ? null : _restoreBackup,
                      icon: const Icon(Icons.restore),
                      label: const Text('Restore Backup'),
                    ),
                  ),
                  if (_isWorking) ...[
                    const SizedBox(height: 20),
                    const Center(child: CircularProgressIndicator()),
                    const SizedBox(height: 8),
                    const Center(child: Text('Please wait...')),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline),
                      SizedBox(width: 10),
                      Text(
                        'Important Information',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  Text(
                    '• Keep backup files in a safe location.\n'
                    '• Create backups regularly.\n'
                    '• Restore replaces the existing database.\n'
                    '• Only use valid ChakkiFlow JSON backups.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
