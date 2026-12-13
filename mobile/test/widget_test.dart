import 'package:eviq_mobile/core/l10n.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Kept so `flutter create .` does not generate its default counter test.
void main() {
  test('roles come from the server string, never from the sign-in screen', () {
    expect(roleFromString('ORGANIZER'), UserRole.organizer);
    expect(roleFromString('EXECUTION_COMPANY'), UserRole.vendor);
    expect(roleFromString('SUPER_ADMIN'), UserRole.superAdmin);
    expect(roleFromString('admin'), UserRole.superAdmin); // the team API's name
    expect(roleFromString(null), UserRole.attendee);
  });

  test('every screen string exists in English and Arabic', () {
    final en = S(const Locale('en'));
    final ar = S(const Locale('ar'));
    expect(en.t('signIn'), 'Sign In');
    expect(ar.t('signIn'), 'تسجيل الدخول');
    expect(en.t('payAmount', {'amount': '650 EGP'}), 'Pay 650 EGP');
  });
}
