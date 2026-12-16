import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLanguage { english, urdu }

class AppLanguageController extends AsyncNotifier<AppLanguage> {
  static const String _languageKey = 'app_language';

  @override
  Future<AppLanguage> build() async {
    final preferences = await SharedPreferences.getInstance();
    final savedLanguage = preferences.getString(_languageKey);

    return savedLanguage == 'urdu' ? AppLanguage.urdu : AppLanguage.english;
  }

  Future<void> setLanguage(AppLanguage language) async {
    final preferences = await SharedPreferences.getInstance();

    await preferences.setString(
      _languageKey,
      language == AppLanguage.urdu ? 'urdu' : 'english',
    );

    state = AsyncData(language);
  }
}

final appLanguageProvider =
    AsyncNotifierProvider<AppLanguageController, AppLanguage>(
      AppLanguageController.new,
    );
