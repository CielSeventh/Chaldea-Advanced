import 'dart:async';
import 'dart:io';

import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chaldea/app/modules/battle/teams/teams_query_page.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/api/api.dart';
import 'package:chaldea/models/models.dart';
import 'package:chaldea/packages/app_info.dart';
import 'package:chaldea/packages/language.dart';
import 'package:chaldea/packages/logger.dart';
import 'package:chaldea/utils/utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory appDir;
  final List<(String, String)> sent = [];

  setUpAll(() async {
    appDir = await Directory.systemTemp.createTemp('chaldea_report_test');
    await db.initiateForTest(testAppPath: appDir.path);
    await db.settings.setLanguage(Language.en);
    isEasyLoadingAttached = true;
  });

  setUp(() {
    sent.clear();
    db.settings.network.forceOnline = true;
    db.settings.secrets.user
      ..info = UserInfo(id: 1, name: 'reporter')
      ..accessToken = 'fake-token';
  });

  tearDownAll(() async {
    isEasyLoadingAttached = false;
    await appDir.delete(recursive: true);
  });

  final record = UserBattleData(
    id: 123,
    ver: 2,
    appVer: '9.8.7',
    userId: 45,
    questId: 94000001,
    phase: 3,
    enemyHash: '1_abcd',
    createdAt: DateTime(2026, 1, 2).timestamp,
    content: '',
    username: '<i>uploader</i>',
  );

  Future<void> openDialog(
    WidgetTester tester, {
    FutureOr<WorkerResponse?> Function()? respond,
    bool isMyTeam = false,
    bool useDefaultSend = false,
  }) async {
    final dialog = useDefaultSend
        ? ReportTeamDialog(record: record, isMyTeam: isMyTeam)
        : ReportTeamDialog(
            record: record,
            isMyTeam: isMyTeam,
            sendReport: (subject, html) async {
              sent.add((subject, html));
              return respond?.call();
            },
          );
    await tester.pumpWidget(
      MaterialApp(
        builder: EasyLoading.init(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog(context: context, builder: (_) => dialog),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester, String reason) async {
    await tester.enterText(find.byType(TextFormField), reason);
    await tester.tap(find.text(S.current.feedback_send));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // Lets the toast disappear so that no timer remains.
  Future<void> finish(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  void expectKept(String reason) {
    expect(find.byType(ReportTeamDialog), findsOneWidget);
    expect(find.widgetWithText(TextFormField, reason), findsOneWidget);
  }

  testWidgets('빈 사유는 보내지 않는다', (tester) async {
    await openDialog(tester, respond: WorkerResponse.new);
    await send(tester, ' \n ');
    expect(sent, isEmpty);
    expect(find.text(S.current.empty_hint), findsOneWidget);
    expect(find.byType(ReportTeamDialog), findsOneWidget);
    await finish(tester);
  });

  testWidgets('연결이 없으면 보내지 않고 입력을 유지한다', (tester) async {
    db.settings.network.forceOnline = false;
    await openDialog(tester, respond: WorkerResponse.new);
    await send(tester, 'offline reason');
    expect(sent, isEmpty);
    expect(find.text(S.current.error_no_internet), findsOneWidget);
    expectKept('offline reason');
    await finish(tester);
  });

  final failures = <String, WorkerResponse? Function()>{
    '오류 응답': () => WorkerResponse(error: 'rejected'),
    'null 응답': () => null,
  };
  for (final MapEntry(key: name, value: respond) in failures.entries) {
    testWidgets('$name 때 실패를 알리고 입력을 유지한다', (tester) async {
      await openDialog(tester, respond: respond);
      await send(tester, 'some reason');
      expect(sent, hasLength(1));
      expect(find.text(S.current.sending_failed), findsOneWidget);
      expectKept('some reason');
      await finish(tester);
    });
  }

  testWidgets('전송 중 예외가 나도 입력을 유지한다', (tester) async {
    await openDialog(tester, respond: () => throw 'connection lost');
    await send(tester, 'some reason');
    expect(find.text('connection lost'), findsOneWidget);
    expectKept('some reason');
    await finish(tester);
  });

  testWidgets('신고에 필요한 내용만 이스케이프해 보내고 창을 닫는다', (tester) async {
    AppInfo.deviceParams['fake'] = 'fake-device-value';
    addTearDown(() => AppInfo.deviceParams.remove('fake'));
    logger.i('fake-log-value');

    await openDialog(tester, respond: WorkerResponse.new);
    await send(tester, '<b>bad</b>\nsecond line of the reason');
    expect(find.byType(ReportTeamDialog), findsNothing);

    final (subject, html) = sent.single;
    expect(subject, '[Team] <b>bad</b>\nsecond li');
    expect(html, startsWith('<h3>Body</h3>Team: '));
    final lines = html.substring('<h3>Body</h3>'.length).split('<br/>');
    expect(lines, [
      'Team: https:&#47;&#47;worker.chaldea.center&#47;api&#47;v4&#47;team&#47;123?decode=1',
      'Team: https:&#47;&#47;link.chaldea.center&#47;laplace&#47;share&#47;?id=123',
      'Quest: https:&#47;&#47;apps.atlasacademy.io&#47;db&#47;JP&#47;quest&#47;94000001&#47;3?hash=1_abcd',
      'Lv. null null',
      'War: null',
      'ID: 123',
      'Uploader: &lt;i&gt;uploader&lt;&#47;i&gt;',
      'Reporter: reporter',
      'Reason:',
      '&lt;b&gt;bad&lt;&#47;b&gt;',
      'second line of the reason',
    ]);
    for (final value in ['fake-device-value', 'fake-log-value', 'fake-token', AppInfo.uuid]) {
      expect(html, isNot(contains(value)));
    }
    await finish(tester);
  });

  testWidgets('토큰이 없으면 이름이 남아 있어도 신고자를 넣지 않는다', (tester) async {
    db.settings.secrets.user.accessToken = null;
    await openDialog(tester, respond: WorkerResponse.new);
    await send(tester, 'some reason');
    expect(sent.single.$2, isNot(contains('Reporter')));
    expect(sent.single.$2, isNot(contains('reporter')));
    await finish(tester);
  });

  testWidgets('자기 팀은 정보만 보여 준다', (tester) async {
    await openDialog(tester, isMyTeam: true);
    expect(find.textContaining('No.123'), findsOneWidget);
    expect(find.textContaining('2026-01-02'), findsOneWidget);
    expect(find.textContaining('9.8.7'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text(S.current.feedback_send), findsNothing);
  });

  testWidgets('디버그 빌드의 기본 전송은 요청하지 않는다', (tester) async {
    final requests = <Uri>[];
    await HttpOverrides.runZoned(() async {
      await openDialog(tester, useDefaultSend: true);
      await send(tester, 'some reason');
    }, createHttpClient: (_) => _RecordingHttpClient(requests));
    expect(find.byType(ReportTeamDialog), findsNothing);
    expect(requests, isEmpty);
    await finish(tester);
  });
}

// Records the address and never answers, so nothing leaves this machine.
class _RecordingHttpClient extends Fake implements HttpClient {
  final List<Uri> requests;
  _RecordingHttpClient(this.requests);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) {
    requests.add(url);
    return Completer<HttpClientRequest>().future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
