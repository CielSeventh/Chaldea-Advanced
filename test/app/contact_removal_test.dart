import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:chaldea/app/modules/auth/forgot_password_page.dart';
import 'package:chaldea/app/modules/battle/battle_home.dart';
import 'package:chaldea/app/modules/home/settings_page.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';
import 'package:chaldea/packages/app_info.dart';
import 'package:chaldea/packages/language.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory appDir;

  setUpAll(() async {
    appDir = await Directory.systemTemp.createTemp('chaldea_contact_test');
    await db.initiateForTest(testAppPath: appDir.path);
    await db.settings.setLanguage(Language.en);
  });

  tearDownAll(() async {
    await appDir.delete(recursive: true);
  });

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pump();
  }

  testWidgets('비밀번호 찾기는 두 방법만 보여 주고 현재 기기 ID를 복사한다', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    await pumpPage(tester, const ForgotPasswordPage());
    expect(find.text(S.current.auth_method_email_reset_title), findsOneWidget);
    expect(find.text(S.current.auth_method_device_verify_title), findsOneWidget);
    expect(find.byIcon(Icons.support_agent_outlined), findsNothing);

    expect(find.widgetWithText(ListTile, S.current.auth_device_id), findsOneWidget);
    expect(find.text(AppInfo.uuid), findsOneWidget);
    expect(find.widgetWithText(TextField, AppInfo.uuid), findsNothing);
    await tester.tap(find.byIcon(Icons.copy));
    await tester.pump();
    expect(copied, AppInfo.uuid);
  });

  test('임의 기기 ID 안내에 동의와 재시작 설명이 없다', () async {
    for (final language in Language.supportLanguages) {
      final hint = (await S.load(language.locale)).auth_device_id_random_hint;
      expect(hint, isNotEmpty);
      expect(hint, isNot(matches(RegExp('consent|restart|同意|重启', caseSensitive: false))));
    }
    await S.load(Language.en.locale);
  });

  testWidgets('설정에 문의 항목이 없다', (tester) async {
    await pumpPage(tester, SettingsPage());
    expect(find.text(S.current.privacy_center), findsOneWidget);
    expect(find.text(S.current.settings_documents), findsOneWidget);
    expect(find.text(S.current.about_feedback), findsNothing);
  });

  testWidgets('전투 시뮬레이터 첫 화면에 FAQ와 Bugs만 남는다', (tester) async {
    await pumpPage(tester, BattleHomePage());
    expect(find.text(S.current.faq), findsOneWidget);
    expect(find.text('Bugs'), findsOneWidget);
    expect(find.text(S.current.about_feedback), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}
