import 'package:shared_preferences/shared_preferences.dart';

class BusinessProfile {
  final String businessName;
  final String phoneNumber;
  final String address;

  const BusinessProfile({
    this.businessName = '',
    this.phoneNumber = '',
    this.address = '',
  });

  static const _businessNameKey = 'business_name';
  static const _phoneNumberKey = 'business_phone_number';
  static const _addressKey = 'business_address';

  static Future<BusinessProfile> load() async {
    final preferences = await SharedPreferences.getInstance();

    return BusinessProfile(
      businessName: preferences.getString(_businessNameKey) ?? '',
      phoneNumber: preferences.getString(_phoneNumberKey) ?? '',
      address: preferences.getString(_addressKey) ?? '',
    );
  }

  Future<void> save() async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.setString(_businessNameKey, businessName);
    await preferences.setString(_phoneNumberKey, phoneNumber);
    await preferences.setString(_addressKey, address);
  }
}
