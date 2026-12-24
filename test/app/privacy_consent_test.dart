import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chaldea/app/api/chaldea.dart';
import 'package:chaldea/app/app.dart';
import 'package:chaldea/app/chaldea.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';
import 'package:chaldea/packages/language.dart';
import 'package:chaldea/utils/utils.dart';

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
    appDir = await Directory.systemTemp.createTemp('chaldea_consent_test');
    await db.initiateForTest(testAppPath: appDir.path);
    await db.settings.setLanguage(Language.en);
  });

  tearDownAll(() async {
    HttpOverrides.global = null;
    await appDir.delete(recursive: true);
  });

  Future<void> pumpApp(WidgetTester tester, {required bool accepted}) async {
    _requests.clear();
    db.settings.display.privacy = PrivacySetting(
      accepted: accepted,
      acceptedVersion: accepted ? kPrivacyPolicyVersion : 0,
    );
    db.settings.network.autoUpdateApp = false;
    db.settings.misc.lastBackup = DateTime.now().timestamp;
    rootRouter.appState.consentPending = !accepted;
    await tester.pumpWidget(Chaldea());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
    await CachedApi.cacheManager.clearCache();
    ErrorWidget.builder = errorWidgetBuilder;
  }

  for (final agreed in [true, false]) {
    testWidgets('동의 창에서 ${agreed ? '동의' : '거절'}하기 전에는 아무 요청도 보내지 않는다', (tester) async {
      await pumpApp(tester, accepted: false);
      final button = find.text(agreed ? S.current.consent_agree : S.current.consent_disagree);
      expect(button, findsOneWidget);
      expect(_requests, isEmpty);

      await tester.tap(button);
      await tester.pump(const Duration(seconds: 1));
      expect(db.settings.display.privacy.accepted, agreed);
      expect(hasConfigRequest(), isTrue);
      await closeApp(tester);
    });
  }

  testWidgets('이미 동의했으면 시작할 때 바로 원격 설정을 요청한다', (tester) async {
    await pumpApp(tester, accepted: true);
    expect(find.text(S.current.consent_agree), findsNothing);
    expect(hasConfigRequest(), isTrue);
    await closeApp(tester);
  });
}
