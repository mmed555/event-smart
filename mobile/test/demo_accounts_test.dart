import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/models/vendor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mock mode uses the team backend's demo accounts (event-smart-backend
/// docs/demo-accounts.md), so the same e-mails and password work on Live.
void main() {
  final auth = MockAuthRepository();

  test('the backend demo password and e-mails sign in, with the right role', () async {
    expect(MockStore.demoPassword, 'Demo12345!');
    final expected = {
      'admin@smartevent.com': UserRole.superAdmin,
      'demo.organizer1@demo.smartevent.local': UserRole.organizer,
      'demo.organizer2@demo.smartevent.local': UserRole.organizer,
      'sara.mansour@demo.smartevent.local': UserRole.attendee,
      'vendor.catering@demo.smartevent.local': UserRole.vendor,
      'vendor.audio@demo.smartevent.local': UserRole.vendor,
      'vendor.security@demo.smartevent.local': UserRole.vendor,
      'vendor.photo@demo.smartevent.local': UserRole.vendor,
      'vendor.pending@demo.smartevent.local': UserRole.vendor,
      'vendor.rejected@demo.smartevent.local': UserRole.vendor,
    };
    for (final entry in expected.entries) {
      final session = await auth.signIn(entry.key, MockStore.demoPassword);
      expect(session.user.role, entry.value, reason: entry.key);
    }
  });

  test('the pending and rejected vendors carry their KYC state', () {
    KycStatus? kyc(String email) => MockStore.moreDemoUsers.firstWhere((u) => u.email == email).kycStatus;
    expect(kyc('vendor.pending@demo.smartevent.local'), KycStatus.pending);
    expect(kyc('vendor.rejected@demo.smartevent.local'), KycStatus.rejected);
  });
}
