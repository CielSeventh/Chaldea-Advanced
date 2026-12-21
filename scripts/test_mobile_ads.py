import json
import plistlib
import re
import struct
import subprocess
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SDK = re.compile(r'gromore|unionad|open_?ad_?sdk|'
                 r'(?<![a-z0-9])(?:lib)?pangle|pangolin|bytedance|buadsdk|ads-cn|'
                 r'TTFileProvider|SKAdNetworkItems|'
                 r'AppAds\.|BannerAdWidget|AdSettingPage|AdTestPage|APP_BUNDLE_CONFIG_JSON', re.I)


def contains_ads(source, *, dart=False):
    if dart:
        return SDK.search(source) is not None
    source = re.sub(r'<!--.*?-->', '', source, flags=re.S)
    source = re.sub(r'<uses-permission\b[^>]*tools:node="remove"[^>]*>', '', source)
    return SDK.search(source) is not None or 'permission.AD_ID' in source or 'NSUserTrackingUsageDescription' in source


class MobileAdsTest(unittest.TestCase):
    def test_residue(self):
        for text in ('flutter_gromore_ads', 'flutter_unionad', 'unionad_ios', 'GroMoreSplash.register',
                     'Pangle', 'PangleSdk', 'io.bidmachine.adapters.pangle', 'libpangle.so',
                     'BUAdSDK', 'Ads-CN-Beta', 'AppAds.init()', 'TTFileProvider', 'permission.AD_ID'):
            self.assertTrue(contains_ads(text), text)
        for text in ('sweepAngle', 'topAngle', 'spangle'):
            self.assertFalse(contains_ads(text), text)
        self.assertFalse(contains_ads('<uses-permission android:name="permission.AD_ID" tools:node="remove" />'))

    def test_mobile_sources(self):
        paths = [ROOT / name for name in ('pubspec.yaml', 'pubspec.lock', 'ios/Podfile.lock',
                                         'ios/Chaldea.xcodeproj/project.pbxproj', 'android/app/proguard-rules.pro',
                                         '.dart_tool/package_config.json', '.flutter-plugins-dependencies',
                                         'android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java',
                                         'ios/Runner/GeneratedPluginRegistrant.m',
                                         '.github/workflows/deploy-github-release.yml')]
        for pattern in ('lib/**/*.dart', 'android/**/*.kts', 'android/app/src/**/*.kt',
                        'android/app/src/**/*.java', 'android/app/src/**/AndroidManifest.xml',
                        'ios/Chaldea/**/*.swift', 'ios/Chaldea/**/*.strings', 'ios/Chaldea/Info.plist',
                        'ios/Chaldea/GeneratedPluginRegistrant.m', 'ios/Chaldea/PrivacyInfo.xcprivacy'):
            paths.extend(ROOT.glob(pattern))
        for path in paths:
            with self.subTest(path=path.relative_to(ROOT)):
                self.assertFalse(contains_ads(path.read_text(), dart=path.suffix == '.dart'))

    def test_ios_registration(self):
        project = (ROOT / 'ios/Chaldea.xcodeproj/project.pbxproj').read_text()
        bridge = (ROOT / 'ios/Chaldea/Chaldea-Bridging-Header.h').read_text()
        for suffix in ('h', 'm'):
            relative = f'../Runner/GeneratedPluginRegistrant.{suffix}'
            self.assertTrue((ROOT / 'ios/Chaldea' / relative).is_file())
            self.assertIn(f'path = "{relative}";', project)
        self.assertIn('#import "../Runner/GeneratedPluginRegistrant.h"', bridge)

    def test_privacy(self):
        privacy = plistlib.loads((ROOT / 'ios/Chaldea/PrivacyInfo.xcprivacy').read_bytes())
        self.assertFalse(privacy['NSPrivacyTracking'])
        self.assertFalse(privacy.get('NSPrivacyTrackingDomains'))
        self.assertNotIn('ThirdPartyAdvertising', str(privacy))
        manifest = (ROOT / 'android/app/src/play/AndroidManifest.xml').read_text()
        self.assertIn('android.permission.REQUEST_INSTALL_PACKAGES" tools:node="remove"', manifest)
        catalog = json.loads((ROOT / 'res/assets/privacy_permissions.json').read_text())
        self.assertFalse(catalog['runtime_authorization_verified'])
        targets = {(row['platform'], row['flavor']): row for row in catalog['targets']}
        for key in [('android', 'github'), ('android', 'play'), ('android', 'fdroid'), ('ios', None)]:
            row = targets[key]
            self.assertFalse(contains_ads(json.dumps(row['declarations'])))
            if row['status'] == 'unverified':
                self.assertEqual(row['declarations'], [])
                self.assertEqual(row['limitations'], ['no_artifact'])

    def test_play_bundle(self):
        # ELF64 헤더와 PT_LOAD 한 개만 구성해 정렬 검사와 광고 검사를 분리한다.
        library = bytearray(120)
        library[:6] = b'\x7fELF\x02\x01'
        struct.pack_into('<Q', library, 32, 64)
        struct.pack_into('<HH', library, 54, 56, 1)
        struct.pack_into('<I', library, 64, 1)
        cases = [
            (0x4000, '', '', ''),
            (0x4000, 'sweepAngle\x00topAngle\x00spangle', '', ''),
            (0x4000, 'Lio/bidmachine/adapters/pangle/Adapter;', '', 'pangle'),
            (0x4000, 'com.pangle.sdk', '', 'pangle'),
            (0x4000, 'Lcom/example/PangleSdk;', '', 'Pangle'),
            (0x4000, '', '', 'libpangle.so'),
            (0x1000, '', '', 'p_align=0x1000'),
            (0x4000, 'Lcom/example/UnionadPlugin;', '', 'Unionad'),
            (0x4000, '', 'com.google.android.gms.permission.AD_ID', 'permission.AD_ID'),
        ]
        with tempfile.TemporaryDirectory() as directory:
            bundle = Path(directory) / 'test.aab'
            for alignment, dex, permission, error in cases:
                with self.subTest(error=error):
                    struct.pack_into('<Q', library, 112, alignment)
                    with zipfile.ZipFile(bundle, 'w') as archive:
                        for name in ('libapp.so', 'libflutter.so'):
                            archive.writestr('base/lib/arm64-v8a/' + name, library)
                        if error == 'libpangle.so':
                            archive.writestr('base/lib/arm64-v8a/libpangle.so', library)
                        archive.writestr('base/dex/classes.dex', dex)
                        archive.writestr('base/manifest/AndroidManifest.xml', permission.encode('utf-16-le'))
                    result = subprocess.run(['dart', 'scripts/verify_aab_16kb.dart', bundle], cwd=ROOT,
                                            capture_output=True, text=True)
                    self.assertEqual(result.returncode, 1 if error else 0, result.stderr)
                    if error:
                        self.assertIn(error, result.stderr)
