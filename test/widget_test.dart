import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toplan_oyna/features/events/data/mock_seed_data.dart';
import 'package:toplan_oyna/features/events/presentation/widgets/payment_tracker_card.dart';
import 'package:toplan_oyna/main.dart';

void main() {
  testWidgets('Toplan & Oyna boots into Discover flow and renders seeded events',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: ToplanOynaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Toplan & Oyna'), findsOneWidget);
    expect(find.text('Ekle'), findsOneWidget);
    expect(find.text('Bul'), findsOneWidget);
    expect(find.text('Maçlarım'), findsOneWidget);
    expect(
      find.textContaining('Kadıköy Moda Halı Saha 7v7'),
      findsOneWidget,
    );
  });

  test('Post-event No-Show attendance reduces reliability_score by 15 points',
      () {
    final store = DemoBackendStore.instance;
    final burakBefore = store.profiles['u-burak']!.reliabilityScore;

    store.submitAttendance(
      eventId: 'ev-past-atasehir',
      attendanceByParticipantId: {
        'p-50': true, // Mert attended
        'p-51': true, // Caner attended
        'p-52': false, // Burak No-Show -> -15 points!
        'p-53': true, // Emre attended
      },
    );

    final burakAfter = store.profiles['u-burak']!.reliabilityScore;
    expect(burakAfter, equals(burakBefore - 15));
  });

  test('Team balancer, QR check-in, Elo score update and weekly spawn work', () {
    final store = DemoBackendStore.instance;
    store.balanceTeams('ev-moda-7v7');
    final parts = store.participantsByEvent['ev-moda-7v7']!;
    final aCount = parts.where((p) => p.teamSide.dbValue == 'A').length;
    final bCount = parts.where((p) => p.teamSide.dbValue == 'B').length;
    expect((aCount - bCount).abs() <= 1, isTrue);

    final checked = store.checkInWithQr(
      eventId: 'ev-moda-7v7',
      userId: DemoBackendStore.demoCaptainId,
    );
    expect(checked, isTrue);

    final eloBefore =
        store.profiles[DemoBackendStore.demoCaptainId]!.eloRating;
    store.recordScore(eventId: 'ev-past-atasehir', scoreA: 6, scoreB: 4);
    final eloAfter = store.profiles[DemoBackendStore.demoCaptainId]!.eloRating;
    expect(eloAfter, equals(eloBefore + 16));

    final spawned = store.spawnNextWeeklyEvent('ev-moda-7v7');
    expect(spawned.isRecurringWeekly, isTrue);

    final masked = PaymentTrackerCard.maskIbanText(
      'TR44 0006 2000 1890 0006 2981 10',
    );
    expect(masked, equals('TR44 •••• •••• •••• •••• 10'));
    expect(masked.contains('1890'), isFalse);

    store.reportEvent(
      eventId: 'ev-moda-7v7',
      reporterId: 'u-selin',
      reason: 'suspicious_iban',
    );
    expect(store.eventReports, isNotEmpty);

    final isBlocked = store.toggleBlockUser(
      blockerId: DemoBackendStore.demoCaptainId,
      targetId: 'u-burak',
    );
    expect(isBlocked, isTrue);
    expect(
      store.getBlockedUsers(DemoBackendStore.demoCaptainId),
      contains('u-burak'),
    );

    final tempUser = store.signInDemo(
      email: 'silinecek@toplanoyna.app',
      fullName: 'Silinecek Hesap',
      isNewSignup: true,
    );
    expect(store.profiles.containsKey(tempUser.id), isTrue);
    store.deleteCurrentAccount();
    expect(store.profiles.containsKey(tempUser.id), isFalse);
    expect(store.currentUserId, isNull);
  });
}
