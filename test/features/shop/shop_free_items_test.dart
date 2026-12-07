import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:somasmart_flutter/core/theme/theme_provider.dart';
import 'package:somasmart_flutter/features/account/presentation/controllers/account_controller.dart';
import 'package:somasmart_flutter/features/settings/presentation/controllers/settings_controller.dart';
import 'package:somasmart_flutter/features/shop/domain/models/shop_models.dart';
import 'package:somasmart_flutter/features/shop/presentation/controllers/shop_controller.dart';
import 'package:somasmart_flutter/features/shop/presentation/screens/shop_screen.dart';

// There is no shop payment yet: only free items can be added to an account.
// Before, "Buy" unlocked priced books without any payment.

ShopItem _item(String id, Map<String, dynamic> extra) => ShopItem.fromJson({
      'id': id,
      'title_en': 'Book $id',
      'cover_image': '',
      ...extra,
    });

void main() {
  group('ShopItem.canAddFree', () {
    test('free when price is 0, is_free is set, or the discount price is 0', () {
      expect(_item('a', {'price': 0}).canAddFree, isTrue);
      expect(_item('b', {'price': 5000, 'is_free': true}).canAddFree, isTrue);
      expect(_item('c', {'price': 5000, 'discount_price': 0}).canAddFree, isTrue);
    });

    test('priced items cannot be added without paying', () {
      expect(_item('d', {'price': 5000}).canAddFree, isFalse);
      expect(_item('e', {'price': 0, 'discount_price': 1000}).canAddFree, isFalse);
      expect(_item('f', {'price': 5000, 'discount_price': 3000}).effectivePrice, 3000);
    });

    test('copyWith keeps is_free', () {
      final item = _item('g', {'price': 5000, 'is_free': true}).copyWith(isPurchased: true);
      expect(item.canAddFree, isTrue);
      expect(item.isPurchased, isTrue);
    });
  });

  testWidgets('a priced book shows "Coming soon" instead of a Buy button', (tester) async {
    SharedPreferences.setMockInitialValues({'somasmart_language': 'en'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        languageProvider.overrideWith((ref) => _Lang('en')),
        userProfileProvider.overrideWith(() => _Profile()),
        shopItemsProvider.overrideWith((ref) async => [
              _item('paid', {'price': 5000}),
              _item('free', {'price': 0}),
            ]),
      ],
      child: const MaterialApp(home: ShopScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Book paid'), findsOneWidget);
    expect(find.text('Book free'), findsOneWidget);
    expect(find.byKey(const ValueKey('shop-coming-soon')), findsOneWidget);
    expect(find.text('Coming soon'), findsOneWidget);
    expect(find.text('Get'), findsOneWidget);
    expect(find.text('Buy'), findsNothing);
  });
}

class _Lang extends StateNotifier<String> implements LanguageNotifier {
  _Lang(super.state);
  @override
  Future<void> setLanguage(String lang) async => state = lang;
}

class _Profile extends UserProfileNotifier {
  @override
  Future<UserProfile?> build() async => UserProfile(
        id: 'u',
        email: 'u@x.tz',
        fullName: 'Student',
        phone: '',
        role: 'student',
        subscriptionStatus: 'free',
        createdAt: DateTime.now().toUtc(),
      );
}
