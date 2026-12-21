import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:chaldea/app/tools/app_update.dart';
import 'package:chaldea/models/userdata/battle.dart';
import 'package:chaldea/models/userdata/version.dart';
import 'package:chaldea/packages/app_info.dart';

void main() {
  const project = 'https://github.com/CielSeventh/Chaldea-Advanced';

  Map<String, dynamic> release(String filename, {String repository = project}) {
    return {
      'name': 'Chaldea-Advanced v2.6.3-001',
      'tag_name': 'v2.6.3-001',
      'published_at': '2026-12-21T00:00:00Z',
      'body': '',
      'prerelease': false,
      'assets': [
        {
          'name': filename,
          'size': 100,
          'digest': 'sha256:example',
          'browser_download_url': '$repository/releases/download/v2.6.3-001/$filename',
        },
      ],
    };
  }

  test('selects the Advanced installer by tag and platform', () {
    for (final suffix in ['android.apk', 'windows.zip', 'linux.tar.gz', 'macos.dmg']) {
      final filename = 'Chaldea-Advanced-v2.6.3-001-$suffix';
      final detail = AppUpdateDetail.fromGitHub(release(filename), suffix);
      expect(detail?.installer.name, filename);
      expect(detail?.release.version.versionString, '2.6.3 (001)');
    }
  });

  test('skips APK updates for desktop-only releases and unrelated assets', () {
    for (final filename in [
      'Chaldea-Advanced-v2.6.3-001-windows.zip',
      'Chaldea-v2.6.3-001-android.apk',
      'SHA256SUMS',
    ]) {
      expect(AppUpdateDetail.fromGitHub(release(filename), 'android.apk'), isNull);
    }
  });

  test('rejects an upstream download URL, a different tag and a prerelease', () {
    const apk = 'Chaldea-Advanced-v2.6.3-001-android.apk';
    final upstream = release(apk, repository: 'https://github.com/chaldea-center/chaldea');
    expect(AppUpdateDetail.fromGitHub(upstream, 'android.apk'), isNull);
    expect(AppUpdateDetail.fromGitHub(release(apk)..['tag_name'] = 'v2.6.3-002', 'android.apk'), isNull);
    expect(AppUpdateDetail.fromGitHub(release(apk)..['draft'] = true, 'android.apk'), isNull);
    expect(AppUpdateDetail.fromGitHub(release(apk)..['prerelease'] = true, 'android.apk'), isNull);
  });

  test('Flutter supplies the upstream compatibility build from pubspec', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(r'^version: *\d+\.\d+\.\d+\+(\d+)', multiLine: true).firstMatch(pubspec)!;
    expect(AppInfo.upstreamBuildNumber, int.parse(match.group(1)!));
  });

  test('package build 1 is Advanced 001 while shared teams use the upstream build', () {
    AppInfo.initiateForTest(version: '2.6.3', buildNumber: '1');
    addTearDown(AppInfo.initiateForTest);
    expect(AppInfo.fullVersion2, '2.6.3 (001)');
    expect(AppInfo.advancedVersion.tag, 'v2.6.3-001');
    expect(AppInfo.buildNumber, 1);
    expect(AppInfo.version.build, AppInfo.upstreamBuildNumber);
    expect(AppInfo.legalese, contains('Based on Chaldea 2.6.3 (${AppInfo.upstreamBuildNumber})'));
    final data = BattleShareData(quest: null, formation: BattleTeamFormation()).toJson();
    expect(data['appBuild'], AppInfo.upstreamBuildNumber);
    expect(data['minBuild'], lessThanOrEqualTo(AppInfo.upstreamBuildNumber));
  });

  test('Advanced builds increase across releases without changing upstream comparisons', () {
    const base = AppVersion(2, 6, 3, 993);
    const first = AdvancedVersion(base, 1);
    final second = AdvancedVersion.tryParseTag('v2.6.3-002')!;
    expect(first.canUpgradeFrom(first), isFalse);
    expect(second.canUpgradeFrom(first), isTrue);
    expect(first.canUpgradeFrom(second, allowSameVersion: true), isFalse);
    expect(AdvancedVersion.tryParseTag('v2.6.4-003')!.canUpgradeFrom(second), isTrue);
    expect(AdvancedVersion.tryParseTag('v2.6.4-001')!.canUpgradeFrom(second), isFalse);
    expect(AdvancedVersion.tryParseTag('v2.6.2-003')!.canUpgradeFrom(second), isFalse);
    expect(AdvancedVersion.tryParseTag('v2.6.3-1000')!.canUpgradeFrom(AdvancedVersion(base, 999)), isTrue);
    expect(base.compareTo(const AppVersion(2, 6, 3, 1)), 0);
  });

  test('only accepts canonical release tags with a positive Advanced build', () {
    for (final tag in ['v2.6.3', '2.6.3-001', 'v2.6.3+993', 'v2.6.3-1', 'v2.6.3-000', 'v2.6.3-0001', 'v2.6.3-beta.1']) {
      expect(AdvancedVersion.tryParseTag(tag), isNull, reason: tag);
    }
  });
}
