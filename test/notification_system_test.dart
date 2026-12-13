import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vedarya/models/notification_record.dart';
import 'package:vedarya/screens/notifications_screen.dart';
import 'package:vedarya/state/app_state.dart';
import 'package:vedarya/theme/app_theme.dart';
import 'package:vedarya/widgets/dashboard_bits.dart';

void main() {
  const size = Size(412, 892);

  group('NotificationRecord Model', () {
    test('parses from JSON correctly', () {
      final json = {
        'id': 123,
        'title': 'Test Title',
        'body': 'Test Body Text',
        'created_at': '2026-08-20T10:00:00Z',
        'kind': 'red',
        'read_at': null,
      };

      final record = NotificationRecord.fromJson(json);

      expect(record.id, '123');
      expect(record.title, 'Test Title');
      expect(record.body, 'Test Body Text');
      expect(record.createdAt, DateTime.parse('2026-08-20T10:00:00Z'));
      expect(record.kind, 'red');
      expect(record.readAt, isNull);
      expect(record.isUnread, isTrue);
    });

    test('parses read notifications correctly', () {
      final json = {
        'id': 'abc-987',
        'title': 'Read Notice',
        'body': 'Already read body',
        'created_at': '2026-08-20T10:00:00Z',
        'kind': 'gold',
        'read_at': '2026-08-20T11:00:00Z',
      };

      final record = NotificationRecord.fromJson(json);

      expect(record.id, 'abc-987');
      expect(record.title, 'Read Notice');
      expect(record.readAt, DateTime.parse('2026-08-20T11:00:00Z'));
      expect(record.isUnread, isFalse);
    });

    test('markRead returns a new updated instance', () {
      final base = NotificationRecord(
        id: '1',
        title: 'Title',
        body: 'Body',
        createdAt: DateTime.now(),
        kind: 'orange',
      );

      expect(base.isUnread, isTrue);

      final now = DateTime.now();
      final updated = base.markRead(now);

      expect(base.isUnread, isTrue); // original immutable instance unchanged
      expect(updated.isUnread, isFalse);
      expect(updated.readAt, now);
      expect(updated.id, base.id);
      expect(updated.title, base.title);
      expect(updated.body, base.body);
      expect(updated.kind, base.kind);
    });
  });

  group('NotificationsScreen Widget', () {
    testWidgets('renders empty state when there are no notifications', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final state = AppState();

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: NotificationsScreen(state: state),
          ),
        ),
      );
      // Let any asynchronous bootstrap calls finish and settle
      await tester.pumpAndSettle();

      // Now override with an empty list and force a rebuild by repumping
      state.notifications = const [];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: NotificationsScreen(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Nothing new'), findsOneWidget);
      expect(
        find.text('Deliveries, faulty returns and warranty alerts show up here.'),
        findsOneWidget,
      );
    });

    testWidgets('renders notification items with correct details', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final state = AppState();

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: NotificationsScreen(state: state),
          ),
        ),
      );
      // Let any asynchronous bootstrap calls finish and settle
      await tester.pumpAndSettle();

      final now = DateTime.now();
      // Now override with custom list and force a rebuild by repumping
      state.notifications = [
        NotificationRecord(
          id: 'n1',
          title: 'Critical Alert',
          body: 'Low pressure detected',
          createdAt: now.subtract(const Duration(minutes: 5)),
          kind: 'red',
        ),
        NotificationRecord(
          id: 'n2',
          title: 'Success Transfer',
          body: 'Transfer received',
          createdAt: now.subtract(const Duration(hours: 1)),
          kind: 'green',
          readAt: now,
        ),
        NotificationRecord(
          id: 'n3',
          title: 'Pending Esc',
          body: 'Waiting approval',
          createdAt: now.subtract(const Duration(days: 2)),
          kind: 'orange',
        ),
        NotificationRecord(
          id: 'n4',
          title: 'Gold Note',
          body: 'Brand gold notification',
          createdAt: now.subtract(const Duration(days: 5)),
          kind: 'gold',
        ),
        NotificationRecord(
          id: 'n5',
          title: 'Cerulean Legacy',
          body: 'Legacy wire value',
          createdAt: now.subtract(const Duration(days: 10)),
          kind: 'cerulean',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: NotificationsScreen(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Nothing new'), findsNothing);

      // Verify all five notification rows are rendered with their titles and bodies
      expect(find.text('Critical Alert'), findsOneWidget);
      expect(find.text('Low pressure detected'), findsOneWidget);

      expect(find.text('Success Transfer'), findsOneWidget);
      expect(find.text('Transfer received'), findsOneWidget);

      expect(find.text('Pending Esc'), findsOneWidget);
      expect(find.text('Waiting approval'), findsOneWidget);

      expect(find.text('Gold Note'), findsOneWidget);
      expect(find.text('Brand gold notification'), findsOneWidget);

      expect(find.text('Cerulean Legacy'), findsOneWidget);
      expect(find.text('Legacy wire value'), findsOneWidget);

      // Verify that NotifRow widgets exist
      expect(find.byType(NotifRow), findsNWidgets(5));
    });
  });
}
