import 'package:material_ui/material_ui.dart';

import '../models/business_profile.dart';

class EditBusinessProfileScreen extends StatefulWidget {
  const EditBusinessProfileScreen({super.key});

  @override
  State<EditBusinessProfileScreen> createState() =>
      _EditBusinessProfileScreenState();
}

class _EditBusinessProfileScreenState extends State<EditBusinessProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final _businessNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;

  bool get _isUrdu => Localizations.localeOf(context).languageCode == 'ur';

  String _t(String english, String urdu) {
    return _isUrdu ? urdu : english;
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await BusinessProfile.load();

      if (!mounted) return;

      _businessNameController.text = profile.businessName;
      _phoneController.text = profile.phoneNumber;
      _addressController.text = profile.address;
    } catch (_) {
      if (mounted) {
        _showMessage(
          _t(
            'Could not load business profile.',
            'کاروباری پروفائل لوڈ نہیں ہو سکا۔',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveProfile() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final profile = BusinessProfile(
        businessName: _businessNameController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        address: _addressController.text.trim(),
      );

      await profile.save();

      if (!mounted) return;

      _showMessage(
        _t(
          'Business profile updated successfully.',
          'کاروباری پروفائل کامیابی سے اپ ڈیٹ ہو گیا۔',
        ),
      );

      Navigator.of(context).pop(true);
    } catch (_) {
      _showMessage(
        _t(
          'Could not save business profile.',
          'کاروباری پروفائل محفوظ نہیں ہو سکا۔',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_t('Edit Business Profile', 'کاروباری پروفائل میں ترمیم')),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    _t(
                      'Update your business information below.',
                      'اپنے کاروبار کی معلومات نیچے اپ ڈیٹ کریں۔',
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _businessNameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: _t('Business Name', 'کاروبار کا نام'),
                      hintText: _t(
                        'Enter business name',
                        'کاروبار کا نام درج کریں',
                      ),
                      prefixIcon: const Icon(Icons.store_outlined),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return _t(
                          'Business name is required.',
                          'کاروبار کا نام درج کرنا ضروری ہے۔',
                        );
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: _t('Phone Number', 'فون نمبر'),
                      hintText: _t(
                        'Enter contact number',
                        'رابطہ نمبر درج کریں',
                      ),
                      prefixIcon: const Icon(Icons.phone_outlined),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _addressController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: _t('Business Address', 'کاروبار کا پتہ'),
                      hintText: _t(
                        'Enter business address',
                        'کاروبار کا پتہ درج کریں',
                      ),
                      prefixIcon: const Icon(Icons.location_on_outlined),
                      border: const OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isSaving ? null : _saveProfile,
                      icon: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined),
                      label: Text(
                        _isSaving
                            ? _t('Saving...', 'محفوظ ہو رہا ہے...')
                            : _t('Save Changes', 'تبدیلیاں محفوظ کریں'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
