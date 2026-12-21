import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:chaldea/models/userdata/local_settings.dart';
import 'package:chaldea/models/userdata/userdata.dart';
import 'package:chaldea/packages/ads/ads.dart';

void main() {
  test('모바일 기본 구현은 테스트 모드에서도 광고와 추적을 지원하지 않는다', () async {
    final ads = AppAdImpl();
    for (final mode in AdRequestMode.values) {
      await ads.init(mode: mode);
      expect(ads.supported, isFalse);
      expect(ads.initialized, isFalse);
      expect(ads.supportSplashAd, isFalse);
      expect(ads.supportInterstitialAd, isFalse);
      expect(ads.supportBannerAd, isFalse);
      expect(await ads.requestAttPermission(), isNull);
    }
  });

  test('구형 광고 설정과 강제 활성화 값을 무시하고 화면 설정과 프로필을 유지한다', () {
    final settings = LocalSettings.fromJson({
      'display': {
        'ad': {'enabled': 'on', 'appOpen': true, 'ignoreRemote': true, 'splash': 'on'},
        'showDebugFab': true,
      },
      'remoteConfig': {
        'ad': {
          'enabled': 'forcedOn',
          'android': {'enabled': 'forcedOn'},
          'ios': {'enabled': 'forcedOn'},
        },
        'blockedErrors': ['sample'],
      },
    });
    final saved = LocalSettings.fromJson(jsonDecode(jsonEncode(settings)));
    expect(saved.display.showDebugFab, isTrue);
    expect(saved.remoteConfig.blockedErrors, ['sample']);
    expect(saved.display.toJson(), isNot(contains('ad')));
    expect(saved.remoteConfig.toJson(), isNot(contains('ad')));
    final users = UserData.fromJson({
      'users': [
        {
          'name': '합성 프로필',
          'ad': {'appOpen': true},
        },
      ],
    });
    expect(UserData.fromJson(jsonDecode(jsonEncode(users))).curUser.name, '합성 프로필');
  });
}
