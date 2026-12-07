/// Phone accounts sign in through a made-up address,
/// `255XXXXXXXXX@phone.somasmart.com`, which has no real mailbox (same rule as
/// the website's `src/lib/phone.js`). Students should see their phone number,
/// not that address.
const phoneAccountDomain = 'phone.somasmart.com';

bool isPhoneAccountEmail(String? email) =>
    email != null && email.trim().toLowerCase().endsWith('@$phoneAccountDomain');

/// `255712345678@phone.somasmart.com` -> `+255 712 345 678`; null for real emails.
String? phoneFromAccountEmail(String? email) {
  if (!isPhoneAccountEmail(email)) return null;
  final digits = email!.trim().split('@').first.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('255')) {
    return '+255 ${digits.substring(3, 6)} ${digits.substring(6, 9)} ${digits.substring(9)}';
  }
  return digits.isEmpty ? null : '+$digits';
}
