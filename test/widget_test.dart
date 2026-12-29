import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:log_kegiatan_harian_operator/models/app_models.dart';
import 'package:log_kegiatan_harian_operator/screens/admin_screen.dart';
import 'package:log_kegiatan_harian_operator/screens/home_screen.dart';
import 'package:log_kegiatan_harian_operator/screens/login_screen.dart';
import 'package:log_kegiatan_harian_operator/screens/register_screen.dart';
import 'package:log_kegiatan_harian_operator/screens/report_detail_screen.dart';
import 'package:log_kegiatan_harian_operator/services/local_storage_service.dart';
import 'package:log_kegiatan_harian_operator/services/notification_service.dart';
import 'package:log_kegiatan_harian_operator/services/supabase_service.dart';
import 'package:log_kegiatan_harian_operator/theme/app_theme.dart';
import 'package:log_kegiatan_harian_operator/utils/csv_exporter.dart';
import 'package:log_kegiatan_harian_operator/utils/date_formatter.dart';
import 'package:log_kegiatan_harian_operator/utils/pdf_exporter.dart';
import 'package:log_kegiatan_harian_operator/utils/qr_payload_builder.dart';
import 'package:qr_flutter/qr_flutter.dart';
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
    testWidgets('Register form requires name and opens from Login',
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

      await tester.ensureVisible(find.text('Daftar & Masuk'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daftar & Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Nama Operator wajib diisi'), findsOneWidget);
      expect(find.text('NIP wajib diisi'), findsNothing);
      expect(find.text('Password wajib diisi'), findsNothing);

      // Register as Admin (Ass. Manager / Foreman / SPV)
      await tester.tap(find.text('Admin'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'Andi Wijaya');
      await tester.enterText(find.byType(TextField).at(1), 'SPV-99');
      await tester.enterText(find.byType(TextField).at(2), 'rahasia');
      await tester.tap(find.text('SPV'));
      await tester.enterText(find.byType(TextField).at(3), '5678');
      await tester.ensureVisible(find.text('Daftar & Masuk'));
      await tester.tap(find.text('Daftar & Masuk'));
      await tester.pumpAndSettle();

      expect(find.byType(AdminScreen), findsOneWidget);
      expect(await storage.verifyApprovalPin('5678'), isTrue);
    });

    testWidgets(
        'HomeScreen requires Jalur, Shift, and at least 1 checklist item to save',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final storage = LocalStorageService();
      const profile = OperatorProfile(
        name: 'Panji Prasetyo',
        employeeId: 'OP-1024',
        jalur: '',
        defaultShift: 'Shift 1',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: HomeScreen(profile: profile, storageService: storage),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('0 dari 15 item diperiksa'), findsOneWidget);

      // Select Jalur 3 and Shift 1 while visible at top
      await tester.tap(find.text('3').first);
      await tester.tap(find.text('Shift 1'));
      await tester.pumpAndSettle();

      // Still disabled until at least 1 checklist item is selected
      final stillDisabled = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Simpan Laporan'),
      );
      expect(stillDisabled.onPressed, isNull);

      // Scroll down slightly if needed and tap first N-OK
      await tester.ensureVisible(find.text('N-OK').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('N-OK').first);
      await tester.pumpAndSettle();

      expect(find.textContaining('1 dari 15 item diperiksa'), findsOneWidget);
      expect(find.textContaining('OK: 0 • N-OK: 1'), findsOneWidget);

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
      expect(find.text('Kelola Operator'), findsOneWidget);

      await tester.tap(find.text('Kelola Operator'));
      await tester.pumpAndSettle();

      expect(find.text('Panji Prasetyo'), findsOneWidget);

      // Admin adds a new operator
      await tester.tap(find.text('Tambah'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(1), 'Budi Santoso');
      await tester.enterText(find.byType(TextField).at(2), 'OP-2050');
      await tester.enterText(find.byType(TextField).at(3), 'pass123');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Budi Santoso'), findsOneWidget);

      // Admin edits Budi Santoso
      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(1), 'Budi Edited');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Budi Edited'), findsOneWidget);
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

    test('Approval generates CHK-YYYYMMDD-XXX, QR payload, and valid PDF bytes',
        () async {
      final storage = LocalStorageService();
      final created = DateTime(2026, 12, 23, 10, 0);
      final log = DailyLog(
        id: 'log-1',
        dateKey: '2026-12-23',
        createdAt: created,
        operatorName: 'Panji Prasetyo',
        employeeId: 'OP-1024',
        jalur: '2',
        shift: 'Shift 1',
        items: const [
          ChecklistItemResult(
            number: 1,
            itemName: 'Check Handle / Tuas',
            status: CheckStatus.ok,
          ),
        ],
        notes: 'Semua aman',
      );
      await storage.addLog(log);

      expect(await storage.verifyApprovalPin('1234'), isTrue);
      expect(await storage.verifyApprovalPin('9999'), isFalse);

      final pendingPdf = await PdfReportExporter.buildPdfBytes(log);
      expect(pendingPdf.length, greaterThan(500));
      expect(String.fromCharCodes(pendingPdf.take(4)), '%PDF');

      final approved = await storage.approveLog(
        log: log,
        approverName: 'Hendra Wijaya',
        approverNip: 'SPV-01',
        approverRole: 'Foreman',
        nowOverride: DateTime(2026, 12, 23, 14, 15),
      );

      expect(approved.isApproved, isTrue);
      expect(approved.approval!.reportCode, 'CHK-20261223-001');

      final qrText = QrPayloadBuilder.buildQrText(approved);
      expect(qrText, contains('APPROVED - DAILY CHECKLIST CRANE'));
      expect(qrText, contains('ID Laporan : CHK-20261223-001'));
      expect(qrText, contains('Disetujui  : Hendra Wijaya (Foreman - NIP: SPV-01)'));
      expect(qrText, contains('Status     : VALID'));

      final approvedPdf = await PdfReportExporter.buildPdfBytes(approved);
      expect(approvedPdf.length, greaterThan(500));
      expect(String.fromCharCodes(approvedPdf.take(4)), '%PDF');
    });

    testWidgets(
        'ReportDetailScreen hides Approve for operator and allows it for Admin',
        (WidgetTester tester) async {
      final storage = LocalStorageService();
      final log = DailyLog(
        id: 'log-2',
        dateKey: '2026-12-23',
        createdAt: DateTime(2026, 12, 23, 10, 0),
        operatorName: 'Panji Prasetyo',
        employeeId: 'OP-1024',
        jalur: '2',
        shift: 'Shift 1',
        items: const [
          ChecklistItemResult(
            number: 1,
            itemName: 'Check Handle / Tuas',
            status: CheckStatus.ok,
          ),
        ],
        notes: '',
      );
      await storage.addLog(log);

      // Operator view: Approve & Sign is hidden
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: ReportDetailScreen(
            log: log,
            storageService: storage,
            canApprove: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Approve & Sign'), findsNothing);

      // Admin view: Approve & Sign is shown with Ass. Manager, Foreman, SPV
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: ReportDetailScreen(
            log: log,
            storageService: storage,
            canApprove: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pending Approval'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);

      await tester.ensureVisible(find.text('Approve & Sign'));
      await tester.tap(find.text('Approve & Sign'));
      await tester.pumpAndSettle();

      expect(find.text('Ass. Manager'), findsOneWidget);
      expect(find.text('Foreman'), findsWidgets);
      expect(find.text('SPV'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), 'Hendra Wijaya');
      await tester.enterText(find.byType(TextField).at(1), 'SPV-01');
      await tester.enterText(find.byType(TextField).at(3), '1234');
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();

      expect(find.text('Approved'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('Export PDF'), findsOneWidget);
      expect(find.text('Share PDF'), findsOneWidget);
    });

    test('SupabaseService syncs logs and operators via REST API', () async {
      final postedTables = <String>[];
      final mockClient = MockClient((request) async {
        if (request.method == 'POST') {
          postedTables.add(request.url.path);
          return http.Response('', 201);
        }
        if (request.method == 'GET' && request.url.path.endsWith('daily_logs')) {
          return http.Response(
            jsonEncode([
              {
                'id': 'remote-1',
                'date_key': '2026-12-29',
                'created_at': '2026-12-29T02:00:00.000Z',
                'operator_name': 'Budi',
                'employee_id': 'OP-1',
                'jalur': '2',
                'shift': 'Shift 1',
                'items': [
                  {
                    'number': 1,
                    'itemName': 'Check Handle / Tuas',
                    'status': 'OK',
                    'keterangan': '',
                  },
                ],
                'notes': '',
                'foreman_name': '',
                'approval': null,
              },
            ]),
            200,
          );
        }
        return http.Response('[]', 200);
      });

      final supabase = SupabaseService(
        client: mockClient,
        baseUrl: 'https://demo.supabase.co',
        anonKey: 'demo-key',
      );
      final storage = LocalStorageService(supabaseService: supabase);

      final log = DailyLog(
        id: 'local-1',
        dateKey: '2026-12-29',
        createdAt: DateTime(2026, 12, 29, 9, 0),
        operatorName: 'Panji',
        employeeId: 'OP-2',
        jalur: '1',
        shift: 'Shift 1',
        items: const [],
        notes: '',
      );
      await storage.addLog(log);
      expect(postedTables, contains('/rest/v1/daily_logs'));

      final mergedLogs = await storage.getLogs();
      expect(mergedLogs.any((l) => l.id == 'remote-1'), isTrue);
      expect(mergedLogs.any((l) => l.id == 'local-1'), isTrue);
    });
  });
}
