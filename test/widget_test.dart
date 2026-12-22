import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:log_kegiatan_harian_operator/models/app_models.dart';
import 'package:log_kegiatan_harian_operator/screens/admin_screen.dart';
import 'package:log_kegiatan_harian_operator/screens/home_screen.dart';
import 'package:log_kegiatan_harian_operator/screens/login_screen.dart';
import 'package:log_kegiatan_harian_operator/screens/register_screen.dart';
import 'package:log_kegiatan_harian_operator/services/local_storage_service.dart';
import 'package:log_kegiatan_harian_operator/services/notification_service.dart';
import 'package:log_kegiatan_harian_operator/theme/app_theme.dart';
import 'package:log_kegiatan_harian_operator/utils/csv_exporter.dart';
import 'package:log_kegiatan_harian_operator/utils/date_formatter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(() {
    NotificationService.disableForTests = true;
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('IndonesianDateFormatter', () {
    test('formats Monday 21 December 2026 in Indonesian', () {
      final date = DateTime(2026, 12, 21, 14, 30);
      expect(
        IndonesianDateFormatter.formatFullDate(date),
        'Senin, 21 Desember 2026',
      );
      expect(IndonesianDateFormatter.formatTime(date), '14:30');
      expect(IndonesianDateFormatter.toDateKey(date), '2026-12-21');
    });
  });

  group('NotificationService Smart Check', () {
    test('schedules today when time is in future and not submitted today', () {
      final loc = tz.getLocation('Asia/Jakarta');
      final now = tz.TZDateTime(loc, 2026, 12, 21, 10, 0);
      final next = NotificationService.instance.computeNextReminderDate(
        hour: 14,
        minute: 30,
        submittedToday: false,
        nowOverride: now,
      );
      expect(next.year, 2026);
      expect(next.month, 12);
      expect(next.day, 21);
      expect(next.hour, 14);
      expect(next.minute, 30);
    });

    test('skips today and schedules tomorrow when already submitted today', () {
      final loc = tz.getLocation('Asia/Jakarta');
      final now = tz.TZDateTime(loc, 2026, 12, 21, 10, 0);
      final next = NotificationService.instance.computeNextReminderDate(
        hour: 14,
        minute: 30,
        submittedToday: true,
        nowOverride: now,
      );
      expect(next.year, 2026);
      expect(next.month, 12);
      expect(next.day, 22);
      expect(next.hour, 14);
      expect(next.minute, 30);
    });
  });

  group('CsvExporter', () {
    test('builds valid CSV with OK/N-OK and Keterangan item', () {
      final log = DailyLog(
        id: '1',
        dateKey: '2026-01-05',
        createdAt: DateTime(2026, 1, 5, 14, 15),
        operatorName: 'Panji Prasetyo',
        employeeId: 'OP-1024',
        jalur: '1 s/d 2',
        shift: 'Shift 1',
        items: const [
          ChecklistItemResult(
            number: 3,
            itemName: 'Check Cross Travel',
            status: CheckStatus.notOk,
            keterangan: 'perbaikan kontrol motor cross',
          ),
        ],
        notes: 'Unit tetap beroperasi',
        foremanName: 'Foreman OS',
      );
      final csv = CsvExporter.buildCsvContent([log]);
      expect(csv, contains('Hari & Tanggal,Waktu Simpan,Operator / Nama'));
      expect(csv, contains('"Senin, 5 Januari 2026"'));
      expect(csv, contains('Panji Prasetyo'));
      expect(csv, contains('1 s/d 2'));
      expect(csv, contains('Check Cross Travel,N-OK,perbaikan kontrol motor cross'));

      expect(
        CsvExporter.buildFileName(
          [log],
          currentMonthOnly: true,
          nowOverride: DateTime(2026, 12, 22),
        ),
        'daily operation check list (Desember 2026).csv',
      );
      expect(
        CsvExporter.buildFileName([log]),
        'daily operation check list (5 Januari 2026).csv',
      );
    });
  });

  group('Widget Tests', () {
    testWidgets('Register form requires name, NIP, password and shows Jalur 1-7',
        (WidgetTester tester) async {
      final storage = LocalStorageService();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: LoginScreen(storageService: storage),
        ),
      );

      await tester.tap(find.text('Belum punya akun? Daftar'));
      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);
      expect(find.text('Jalur 1'), findsOneWidget);
      expect(find.text('Jalur 7'), findsOneWidget);

      await tester.ensureVisible(find.text('Daftar & Masuk'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daftar & Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Nama Operator wajib diisi'), findsOneWidget);
      expect(find.text('NIP wajib diisi'), findsNothing);
      expect(find.text('Password wajib diisi'), findsNothing);
    });

    testWidgets(
        'HomeScreen supports OK / N-OK selection and expands keterangan on N-OK',
        (WidgetTester tester) async {
      final storage = LocalStorageService();
      const profile = OperatorProfile(
        name: 'Panji Prasetyo',
        employeeId: 'OP-1024',
        jalur: '1 s/d 2',
        defaultShift: 'Shift 1',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: HomeScreen(profile: profile, storageService: storage),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('0 dari 15 item diperiksa'), findsOneWidget);

      final saveButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Simpan Laporan'),
      );
      expect(saveButton.onPressed, isNull);

      // Tap N-OK on the first visible item
      await tester.tap(find.text('N-OK').first);
      await tester.pumpAndSettle();

      expect(find.text('1 dari 15 item diperiksa'), findsOneWidget);
      expect(find.text('OK: 0  •  N-OK: 1'), findsOneWidget);
      expect(
        find.byType(TextField),
        findsWidgets,
      );

      final enabledSaveButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Simpan Laporan'),
      );
      expect(enabledSaveButton.onPressed, isNotNull);
    });

    testWidgets('Admin login opens AdminScreen with reports and operator list',
        (WidgetTester tester) async {
      final storage = LocalStorageService();
      await storage.saveProfile(
        const OperatorProfile(
          name: 'Panji Prasetyo',
          employeeId: 'OP-1024',
          jalur: '1 s/d 2',
          defaultShift: 'Shift 1',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: LoginScreen(storageService: storage),
        ),
      );

      await tester.enterText(find.byType(TextField).at(0), 'admin');
      await tester.enterText(find.byType(TextField).at(1), '1234');
      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Masuk'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
      await tester.pumpAndSettle();

      expect(find.byType(AdminScreen), findsOneWidget);
      expect(find.text('Riwayat Laporan'), findsOneWidget);
      expect(find.text('Profil Operator'), findsOneWidget);

      await tester.tap(find.text('Profil Operator'));
      await tester.pumpAndSettle();

      expect(find.text('Panji Prasetyo'), findsOneWidget);
    });

    testWidgets('AdminScreen filters reports by Shift and Jalur shortcuts',
        (WidgetTester tester) async {
      final storage = LocalStorageService();
      await storage.addLog(
        DailyLog(
          id: '1',
          dateKey: '2026-12-21',
          createdAt: DateTime(2026, 12, 21, 14, 0),
          operatorName: 'Panji',
          employeeId: 'OP-1',
          jalur: '1 s/d 2',
          shift: 'Shift 1',
          items: const [
            ChecklistItemResult(
              number: 1,
              itemName: 'Check Handle / Tuas',
              status: CheckStatus.ok,
            ),
          ],
          notes: '',
        ),
      );
      await storage.addLog(
        DailyLog(
          id: '2',
          dateKey: '2026-12-21',
          createdAt: DateTime(2026, 12, 21, 22, 0),
          operatorName: 'Budi',
          employeeId: 'OP-2',
          jalur: '3',
          shift: 'Shift 2',
          items: const [
            ChecklistItemResult(
              number: 1,
              itemName: 'Check Handle / Tuas',
              status: CheckStatus.ok,
            ),
          ],
          notes: '',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: AdminScreen(storageService: storage),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Total: 2 laporan'), findsOneWidget);

      await tester.tap(find.text('Shift 2'));
      await tester.pumpAndSettle();

      expect(find.text('Total: 1 laporan'), findsOneWidget);
      expect(find.textContaining('Budi'), findsOneWidget);

      await tester.tap(find.text('Shift 2'));
      await tester.tap(find.text('Jalur 1 s/d 2'));
      await tester.pumpAndSettle();

      expect(find.text('Total: 1 laporan'), findsOneWidget);
      expect(find.textContaining('Panji'), findsOneWidget);
    });

    test('DailyLog.isEditable allows edit/delete within 1 hour and locks after', () {
      final created = DateTime(2026, 12, 22, 10, 0);
      final log = DailyLog(
        id: '1',
        dateKey: '2026-12-22',
        createdAt: created,
        operatorName: 'Panji',
        employeeId: 'OP-1',
        jalur: '1',
        shift: 'Shift 1',
        items: const [],
        notes: '',
      );

      expect(log.isEditable(now: created.add(const Duration(minutes: 59))), isTrue);
      expect(log.isEditable(now: created.add(const Duration(minutes: 60))), isTrue);
      expect(log.isEditable(now: created.add(const Duration(minutes: 61))), isFalse);
    });

    testWidgets('HomeScreen Riwayat locks edit and delete after 1 hour',
        (WidgetTester tester) async {
      final storage = LocalStorageService();
      final now = DateTime.now();
      await storage.addLog(
        DailyLog(
          id: 'recent',
          dateKey: '2026-12-22',
          createdAt: now.subtract(const Duration(minutes: 10)),
          operatorName: 'Panji',
          employeeId: 'OP-1',
          jalur: '1',
          shift: 'Shift 1',
          items: const [
            ChecklistItemResult(
              number: 1,
              itemName: 'Check Handle / Tuas',
              status: CheckStatus.ok,
            ),
          ],
          notes: '',
        ),
      );
      await storage.addLog(
        DailyLog(
          id: 'expired',
          dateKey: '2026-12-22',
          createdAt: now.subtract(const Duration(hours: 2)),
          operatorName: 'Panji',
          employeeId: 'OP-1',
          jalur: '1',
          shift: 'Shift 1',
          items: const [
            ChecklistItemResult(
              number: 1,
              itemName: 'Check Handle / Tuas',
              status: CheckStatus.ok,
            ),
          ],
          notes: '',
        ),
      );

      const profile = OperatorProfile(
        name: 'Panji',
        employeeId: 'OP-1',
        jalur: '1',
        defaultShift: 'Shift 1',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: HomeScreen(profile: profile, storageService: storage),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();

      final allEditButtons = tester
          .widgetList<IconButton>(
            find.ancestor(
              of: find.byIcon(Icons.edit_outlined),
              matching: find.byType(IconButton),
            ),
          )
          .toList();
      expect(allEditButtons.length, 2);
      expect(allEditButtons[0].onPressed, isNotNull);
      expect(allEditButtons[1].onPressed, isNull);
    });
  });
}
