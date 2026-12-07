import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:somasmart_flutter/core/theme/theme_provider.dart';
import 'package:somasmart_flutter/core/utils/sign_in_identity.dart';
import 'package:somasmart_flutter/features/account/presentation/controllers/account_controller.dart';
import 'package:somasmart_flutter/features/account/presentation/screens/account_screen.dart';
import 'package:somasmart_flutter/features/settings/presentation/controllers/settings_controller.dart';

// Phone accounts sign in through 255…@phone.somasmart.com, which is not a real
// mailbox. The Account page used to show that address as a "verified email".

void main() {
  group('sign-in identity', () {
    test('turns the phone account address into the phone number', () {
      expect(isPhoneAccountEmail('255712345678@phone.somasmart.com'), isTrue);
      expect(isPhoneAccountEmail(' 255712345678@PHONE.somasmart.com '), isTrue);
      expect(phoneFromAccountEmail('255712345678@phone.somasmart.com'), '+255 712 345 678');
    });

    test('real email addresses are left alone', () {
      expect(isPhoneAccountEmail('student@gmail.com'), isFalse);
      expect(isPhoneAccountEmail(null), isFalse);
      expect(phoneFromAccountEmail('student@gmail.com'), isNull);
    });
  });

  Future<void> pumpAccount(WidgetTester tester, String email) async {
    SharedPreferences.setMockInitialValues({'somasmart_language': 'en'});
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(400, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        languageProvider.overrideWith((ref) => _Lang('en')),
        userProfileProvider.overrideWith(() => _Profile(email)),
      ],
      child: const MaterialApp(home: AccountScreen()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('a phone account shows its phone number, not the made-up address', (tester) async {
    await pumpAccount(tester, '255712345678@phone.somasmart.com');
    expect(find.text('+255 712 345 678'), findsOneWidget);
    expect(find.textContaining('phone.somasmart.com'), findsNothing);
    expect(find.text('Sign-in Phone Number'), findsOneWidget);
    expect(find.textContaining('verified'), findsNothing);
  });

  testWidgets('an email account still shows its email', (tester) async {
    await pumpAccount(tester, 'student@gmail.com');
    expect(find.text('student@gmail.com'), findsOneWidget);
    expect(find.text('Email Address'), findsOneWidget);
  });
}

class _Lang extends StateNotifier<String> implements LanguageNotifier {
  _Lang(super.state);
  @override
  Future<void> setLanguage(String lang) async => state = lang;
}

class _Profile extends UserProfileNotifier {
  _Profile(this.email);
  final String email;
  @override
  Future<UserProfile?> build() async => UserProfile(
        id: 'u',
        email: email,
        fullName: 'Student',
        phone: '',
        role: 'student',
        subscriptionStatus: 'free',
        createdAt: DateTime.now().toUtc(),
      );
}
