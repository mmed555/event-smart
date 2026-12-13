import 'package:eviq_mobile/core/api_client.dart';
import 'package:eviq_mobile/data/mock_repositories.dart';
import 'package:eviq_mobile/models/user.dart';
import 'package:eviq_mobile/models/vendor.dart';
import 'package:flutter_test/flutter_test.dart';

/// UR-01: managing one's own account, against the demo backend.
void main() {
  final store = MockStore.instance;
  final account = MockAccountRepository();
  final auth = MockAuthRepository();
  final users = MockStore.demoUsers;
  Matcher refusedWith(int code) => throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', code));

  test('name and preferences are saved and come back at the next sign-in', () async {
    await auth.signIn(users[0].email, MockStore.demoPassword);
    final updated = await account.updateProfile(
      name: 'Ahmed M. Hassan',
      preferences: const AttendeePreferences(categories: ['Design & Creativity'], city: 'Cairo', maxBudget: 300, format: 'IN_PERSON'),
    );
    expect(updated.name, 'Ahmed M. Hassan');
    expect(updated.email, users[0].email); // never changes
    expect(updated.role, UserRole.attendee);

    final again = await auth.signIn(users[0].email, MockStore.demoPassword);
    expect(again.user.name, 'Ahmed M. Hassan');
    expect(again.user.preferences?.categories, ['Design & Creativity']);
    expect(again.user.preferences?.maxBudget, 300);
  });

  test('preferences steer the recommendations', () async {
    await auth.signIn(users[0].email, MockStore.demoPassword);
    await account.updateProfile(name: 'Ahmed Hassan', preferences: const AttendeePreferences(categories: ['Music & Entertainment']));
    final top = (await MockEventRepository().recommended()).first;
    expect(top.category, 'Music & Entertainment');
  });

  test('a name is required', () async {
    await auth.signIn(users[1].email, MockStore.demoPassword);
    await expectLater(account.updateProfile(name: ' '), refusedWith(422));
    await expectLater(account.updateProfile(name: 'Mona Adel', organizationName: ''), refusedWith(422));
    final org = await account.updateProfile(name: 'Mona Adel', organizationName: 'Nile Horizon Events');
    expect(org.organizationName, 'Nile Horizon Events');
  });

  test("a vendor's company name is locked while KYC is pending or verified", () async {
    // The website's demo vendor is verified: its name is locked.
    await auth.signIn(users[2].email, MockStore.demoPassword);
    expect((await account.me()).kycStatus, KycStatus.verified);
    await expectLater(account.updateProfile(name: 'Karim Abbas', organizationName: 'Another name'), refusedWith(409));

    // A new vendor may rename until it sends its documents.
    final fresh = await auth.register(
        name: 'Hany Fawzy', email: 'hany@soundbox.eg', password: 'secret123', role: UserRole.vendor, organizationName: 'SoundBox');
    final id = fresh!.user.id;
    final renamed = await account.updateProfile(name: 'Hany Fawzy', organizationName: 'SoundBox Egypt');
    expect(renamed.organizationName, 'SoundBox Egypt');
    expect(store.vendors[id]!.name, 'SoundBox Egypt'); // what organizers see

    store.kyc[id] = VendorKyc(status: KycStatus.pending, documents: store.kyc[id]!.documents);
    await expectLater(account.updateProfile(name: 'Hany Fawzy', organizationName: 'Another name'), refusedWith(409));
    // Other fields still save.
    expect((await account.updateProfile(name: 'Hany F.', organizationName: 'SoundBox Egypt')).name, 'Hany F.');
  });

  test('the password changes only with the current one, and only to a strong one', () async {
    await auth.signIn(users[3].email, MockStore.demoPassword);
    await expectLater(account.changePassword(current: 'wrong', next: 'newpass123'), refusedWith(403));
    await expectLater(account.changePassword(current: MockStore.demoPassword, next: 'short1'), refusedWith(422));
    await expectLater(account.changePassword(current: MockStore.demoPassword, next: 'nonumbers'), refusedWith(422));
    await account.changePassword(current: MockStore.demoPassword, next: 'newpass123');

    await expectLater(auth.signIn(users[3].email, MockStore.demoPassword), refusedWith(401));
    expect((await auth.signIn(users[3].email, 'newpass123')).user.role, UserRole.superAdmin);
  });

  test('preferences survive the session round trip', () {
    const u = AppUser(
      id: 'usr_1',
      name: 'A',
      email: 'a@b.eg',
      role: UserRole.attendee,
      preferences: AttendeePreferences(categories: ['Technology'], city: 'Giza'),
    );
    final back = AppUser.fromJson(u.toJson());
    expect(back.role, UserRole.attendee);
    expect(back.preferences?.categories, ['Technology']);
    expect(back.preferences?.city, 'Giza');
    expect(back.preferences?.maxBudget, isNull);
    expect(areaOf(UserRole.vendor), 'v');
  });
}
