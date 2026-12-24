import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaldea/app/api/chaldea.dart';
import 'package:chaldea/app/app.dart';
import 'package:chaldea/app/chaldea.dart';
import 'package:chaldea/app/modules/home/bootstrap/bootstrap.dart';
import 'package:chaldea/app/modules/home/subpage/privacy_center_page.dart';
import 'package:chaldea/app/routes/delegate.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';
import 'package:chaldea/packages/language.dart';
import 'package:chaldea/utils/utils.dart';
import 'package:chaldea/widgets/modern/modern.dart';
import 'package:chaldea/widgets/widgets.dart';

final List<Uri> _requests = [];

// Records the address and never answers, so nothing leaves this machine and no retry starts.
class _RecordingHttpClient extends Fake implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) {
    _requests.add(url);
    return Completer<HttpClientRequest>().future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

// Unanswered requests would keep all three slots of the config rate limiter.
class _EmptyConfigAdapter extends Fake implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    _requests.add(options.uri);
    return Future.value(ResponseBody.fromString('{}', 200));
  }
}

class _RecordingHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _RecordingHttpClient();
}

class _TestBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

void main() {
  _TestBinding();
  late Directory appDir;
  final errorWidgetBuilder = ErrorWidget.builder;

  bool hasConfigRequest() => _requests.any((url) => url.path.endsWith('/config.json'));

  setUpAll(() async {
    HttpOverrides.global = _RecordingHttpOverrides();
    CachedApi.cacheManager.createDio = () => Dio()..httpClientAdapter = _EmptyConfigAdapter();
    appDir = await Directory.systemTemp.createTemp('chaldea_consent_test');
    await db.initiateForTest(testAppPath: appDir.path);
    await db.settings.setLanguage(Language.en);
  });

  tearDownAll(() async {
    HttpOverrides.global = null;
    await appDir.delete(recursive: true);
  });

  Future<void> pumpApp(WidgetTester tester, Map<String, dynamic>? privacy) async {
    _requests.clear();
    final now = DateTime.now().timestamp;
    final settings = {
      'formatVersion': LocalSettings.kSettingsFormatVersion,
      'language': Language.en.code,
      'network': {'autoUpdateApp': false},
      'display': {'showWindowFab': false, 'splitMasterRatio': 45, 'privacy': ?privacy},
      'misc': {'lastBackup': now, 'lastLaunchTime': now},
    };
    final userData = {
      'version': UserData.modelVersion,
      'curUserKey': 1,
      'users': [
        {'name': '첫째 프로필'},
        {'name': '둘째 프로필'},
      ],
    };
    await tester.runAsync(() async {
      await File(db.paths.settingsPath).create(recursive: true);
      await File(db.paths.settingsPath).writeAsString(jsonEncode(settings));
      await File(db.paths.userDataPath).create(recursive: true);
      await File(db.paths.userDataPath).writeAsString(jsonEncode(userData));
      await db.loadSettings();
      db.userData = (await db.loadUserData())!;
    });
    await tester.pumpWidget(Chaldea());
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
    await CachedApi.cacheManager.clearCache();
    // The rate limiter measures its one-second period with the real clock.
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    ErrorWidget.builder = errorWidgetBuilder;
  }

  final savedPrivacy = <String, Map<String, dynamic>?>{
    '동의 기록이 없으면': null,
    '예전에 거절했으면': {'accepted': false, 'acceptedVersion': 0, 'consentAsked': true},
    '예전에 동의했으면': {'accepted': true, 'acceptedVersion': 1, 'consentAsked': true, 'crashReportEnabled': true},
    '옛 정책 버전에 동의했으면': {'accepted': true, 'acceptedVersion': 0, 'consentAsked': true},
  };
  for (final MapEntry(key: name, value: privacy) in savedPrivacy.entries) {
    testWidgets('$name 창 없이 바로 시작하고 나머지 설정과 프로필을 보존한다', (tester) async {
      await pumpApp(tester, privacy);
      expect(find.byType(BootstrapPage), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(Dialog), findsNothing);
      expect(hasConfigRequest(), isTrue);
      expect(find.byType(BootstrapPage), findsOneWidget);

      await tester.runAsync(db.saveAll);
      final settings = jsonDecode(File(db.paths.settingsPath).readAsStringSync());
      expect(settings['display'], isNot(contains('privacy')));
      expect(settings['display']['showWindowFab'], isFalse);
      expect(settings['display']['splitMasterRatio'], 45);
      final userData = jsonDecode(File(db.paths.userDataPath).readAsStringSync());
      expect(userData['users'].map((user) => user['name']), ['첫째 프로필', '둘째 프로필']);
      expect(userData['curUserKey'], 1);
      await closeApp(tester);
    });
  }

  for (final loggedIn in [false, true]) {
    testWidgets('개인정보 화면에 정책, 권한, 계정 삭제만 있다 (로그인: $loggedIn)', (tester) async {
      db.settings.secrets.user.accessToken = loggedIn ? 'fake-token' : null;
      addTearDown(() => db.settings.secrets.user.accessToken = null);
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: [S.delegate, ...GlobalMaterialLocalizations.delegates],
          home: PrivacyCenterPage(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TileGroup), findsNWidgets(3));
      expect(find.byType(ListTile), findsNWidgets(2));
      expect(find.byType(ActionRow), findsOneWidget);
      expect(find.widgetWithText(ListTile, S.current.privacy_policy), findsOneWidget);
      expect(find.widgetWithText(ActionRow, S.current.privacy_permissions), findsOneWidget);
      final deleteTile = tester.widget<ListTile>(find.widgetWithText(ListTile, S.current.auth_delete_account));
      expect(deleteTile.enabled, loggedIn);
      expect(find.text(S.current.delete_account_login_required), loggedIn ? findsNothing : findsOneWidget);
    });
  }

  test('화면을 닫으면 push가 결과를 돌려준다', () async {
    final delegate = AppRouterDelegate(rootRouter);
    final result = delegate.push<int>(child: const SizedBox());
    delegate.pages.single.completer.complete(7);
    expect(await result, 7);
  });
}
