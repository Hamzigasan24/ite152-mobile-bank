import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ite152_mobile/controllers/account_controller.dart';
import 'package:ite152_mobile/core/api_client.dart';
import 'package:ite152_mobile/core/token_storage.dart';
import 'package:ite152_mobile/services/account_api_service.dart';
import 'package:ite152_mobile/views/statement_export_view.dart';

void main() {
  const csv = 'reference,description\r\n1,Bayad ₱\r\n';
  const json = '{ "entries": [ {"description": "Bayad ₱"} ] }\n';
  const txt = 'Statement for 123456789012 (PHP)\n1\tBayad ₱\n';
  final formats = [
    ('CSV', 'csv', 'text/csv', utf8.encode(csv), csv),
    ('JSON', 'json', 'application/json', utf8.encode(json), json),
    ('TXT', 'txt', 'text/plain', utf8.encode(txt), txt),
    ('PDF', 'pdf', 'application/pdf', [37, 80, 68, 70, 255, 0], null),
  ];

  for (final (label, extension, mime, body, preview) in formats) {
    testWidgets('$label prepares a statement and shares its unchanged bytes', (
      tester,
    ) async {
      final temporary = Directory.systemTemp.createTempSync('statement-test-');
      addTearDown(() => temporary.deleteSync(recursive: true));
      final messenger = tester.binding.defaultBinaryMessenger;
      const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
      const share = MethodChannel('dev.fluttercommunity.plus/share');
      messenger.setMockMethodCallHandler(pathProvider, (call) async {
        expect(call.method, 'getTemporaryDirectory');
        return temporary.path;
      });
      MethodCall? shared;
      List<int>? sharedBytes;
      messenger.setMockMethodCallHandler(share, (call) async {
        shared = call;
        final file = File((call.arguments['paths'] as List).single as String);
        sharedBytes = file.readAsBytesSync();
        return '';
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(pathProvider, null);
        messenger.setMockMethodCallHandler(share, null);
      });

      var requests = 0;
      await _pumpStatement(tester, (request) async {
        expect(request.url.queryParameters, {
          'account_id': 'account-1',
          'format': extension,
        });
        requests++;
        return http.Response.bytes(body, 200, headers: {'content-type': mime});
      });
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prepare statement'));
      await tester.pumpAndSettle();

      if (preview == null) {
        expect(find.byType(SelectableText), findsNothing);
        expect(
          find.text('Open the saved PDF in a PDF viewer.'),
          findsOneWidget,
        );
      } else {
        expect(
          tester.widget<SelectableText>(find.byType(SelectableText)).data,
          preview,
        );
      }

      final save = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save or share'),
      );
      await tester.runAsync(() async {
        save.onPressed!();
        for (
          var i = 0;
          i < 100 && (shared == null || temporary.listSync().isNotEmpty);
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      expect(shared?.method, 'share');
      final args = shared!.arguments as Map;
      final file = File((args['paths'] as List).single as String);
      expect(file.path, startsWith(temporary.path));
      expect(
        file.uri.pathSegments.last,
        matches(RegExp('^statement_[0-9]{8}\\.$extension\$')),
      );
      expect(sharedBytes, body);
      expect(args['mimeTypes'], [mime]);
      expect(args['originWidth'], greaterThan(0));
      expect(temporary.listSync(), isEmpty);
      expect(requests, 1);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  }

  testWidgets(
    'selected calendar days are inclusive; clearing removes both bounds',
    (tester) async {
      final queries = <Map<String, String>>[];
      await _pumpStatement(tester, (request) async {
        queries.add(request.url.queryParameters);
        return http.Response.bytes(utf8.encode(csv), 200);
      });

      await tester.tap(find.text('Choose date range'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '04/03/2024');
      await tester.enterText(fields.at(1), '04/05/2024');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Prepare statement'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectableText), findsOneWidget);
      expect(queries.single, {
        'account_id': 'account-1',
        'format': 'csv',
        'start_date': DateTime(2024, 4, 3).toUtc().toIso8601String(),
        'end_date': DateTime(
          2024,
          4,
          5,
          23,
          59,
          59,
          999,
          999,
        ).toUtc().toIso8601String(),
      });

      await tester.tap(find.text('Clear date range'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectableText), findsNothing);
      expect(find.text('Save or share'), findsNothing);
      await tester.tap(find.text('Prepare statement'));
      await tester.pumpAndSettle();
      expect(queries.last, {'account_id': 'account-1', 'format': 'csv'});
    },
  );

  testWidgets('an export error is shown inline and can be retried', (
    tester,
  ) async {
    var attempts = 0;
    await _pumpStatement(tester, (_) async {
      attempts++;
      if (attempts == 1) {
        return http.Response('{"detail":"Bank unavailable"}', 503);
      }
      return http.Response.bytes(utf8.encode(csv), 200);
    });
    await tester.tap(find.text('Prepare statement'));
    await tester.pumpAndSettle();
    expect(
      find.text('Unable to prepare the statement. Please try again.'),
      findsOneWidget,
    );
    expect(find.byType(SelectableText), findsNothing);
    expect(find.text('Save or share'), findsNothing);

    await tester.tap(find.text('Prepare statement'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsOneWidget);
  });
}

Future<void> _pumpStatement(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) handler,
) async {
  final client = ApiClient(
    tokenStorage: InMemoryTokenStorage(),
    client: MockClient(handler),
  );
  final controller = AccountController(AccountApiService(client));
  addTearDown(client.dispose);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: StatementExportView(controller: controller, accountId: 'account-1'),
    ),
  );
}
