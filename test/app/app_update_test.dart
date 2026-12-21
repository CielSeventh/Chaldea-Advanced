import 'package:flutter_test/flutter_test.dart';

import 'package:chaldea/app/tools/app_update.dart';

void main() {
  const project = 'https://github.com/CielSeventh/Chaldea-Advanced';

  Map<String, dynamic> release(String filename, {String repository = project}) {
    return {
      'name': 'Chaldea-Advanced v2.6.3',
      'tag_name': 'v2.6.3',
      'published_at': '2026-12-21T00:00:00Z',
      'body': '',
      'prerelease': false,
      'assets': [
        {
          'name': filename,
          'size': 100,
          'digest': 'sha256:example',
          'browser_download_url': '$repository/releases/download/v2.6.3/$filename',
        },
      ],
    };
  }

  test('selects the Advanced installer by tag and platform', () {
    for (final suffix in ['android.apk', 'windows.zip', 'linux.tar.gz']) {
      final filename = 'Chaldea-Advanced-v2.6.3-$suffix';
      final detail = AppUpdateDetail.fromGitHub(release(filename), suffix);
      expect(detail?.installer.name, filename);
      expect(detail?.release.version.versionString, '2.6.3');
    }
  });

  test('skips APK updates for desktop-only releases and unrelated assets', () {
    for (final filename in ['Chaldea-Advanced-v2.6.3-windows.zip', 'Chaldea-v2.6.3-android.apk', 'SHA256SUMS']) {
      expect(AppUpdateDetail.fromGitHub(release(filename), 'android.apk'), isNull);
    }
  });

  test('rejects an upstream download URL, a different tag and a prerelease', () {
    const apk = 'Chaldea-Advanced-v2.6.3-android.apk';
    final upstream = release(apk, repository: 'https://github.com/chaldea-center/chaldea');
    expect(AppUpdateDetail.fromGitHub(upstream, 'android.apk'), isNull);
    expect(AppUpdateDetail.fromGitHub(release(apk)..['tag_name'] = 'v2.6.4', 'android.apk'), isNull);
    expect(AppUpdateDetail.fromGitHub(release(apk)..['prerelease'] = true, 'android.apk'), isNull);
  });
}
