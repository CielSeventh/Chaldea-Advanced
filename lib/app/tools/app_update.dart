import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:path/path.dart' as p;

import 'package:chaldea/app/api/chaldea.dart';
import 'package:chaldea/app/tools/apk_installer.dart';
import 'package:chaldea/app/tools/desktop_updater.dart';
import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/models.dart';
import 'package:chaldea/models/userdata/version.dart';
import 'package:chaldea/packages/app_info.dart';
import 'package:chaldea/packages/network.dart';
import 'package:chaldea/packages/packages.dart';
import 'package:chaldea/utils/utils.dart';
import 'package:chaldea/widgets/widgets.dart';

class AppUpdater {
  const AppUpdater._();

  static bool get supported =>
      !kIsWeb && (DesktopUpgrader.supported || PlatformU.isMacOS || (PlatformU.isAndroid && !AppInfo.isFDroid));

  /// Name of the marker file in the executable folder that toggles the
  /// debug same-version upgrade.
  static const debugUpgradeMarkerFile = 'debug.same_version_upgrade';

  /// Whether a same-version reinstall is allowed to exercise the desktop
  /// upgrade pipeline. Enabled by placing an (empty) file named
  /// [debugUpgradeMarkerFile] next to the executable. File-based (rather
  /// than a source constant or env var) so it can be toggled on a
  /// GUI-launched app by dropping/removing a file, no rebuild needed.
  static bool get debugSameVersionUpgrade {
    if (kIsWeb) return false;

    if (DesktopUpgrader.supported || PlatformU.isAndroid) {
      try {
        final marker = File(p.join(DesktopUpgrader.exeFolder, debugUpgradeMarkerFile));
        if (marker.existsSync()) {
          return true;
        }
      } catch (_) {
        return false;
      }
    }
    if (kDebugMode) return true;
    return false;
  }

  static Completer<AppUpdateDetail?>? _checkCmpl;

  static Future<void> backgroundUpdate() async {
    if (!supported || network.unavailable) return;
    final detail = await check();
    if (detail == null) return;
    if (DateTime.now().difference(detail.release.publishedAt).inHours < 2) {
      return;
    }
    if (PlatformU.isAndroid || PlatformU.isMacOS) {
      final install = await showUpdateAlert(detail);
      if (install == true && kAppKey.currentContext != null) {
        await installUpdate(detail);
      }
      return;
    }
    if (DesktopUpgrader.supported) {
      final install = await showUpdateAlert(detail);
      if (install == true && kAppKey.currentContext != null) {
        await showDesktopUpgradeDialog(kAppKey.currentContext!, detail);
      }
      return;
    }
  }

  static Future showUpdateAlert(AppUpdateDetail detail) async {
    // silent manifest-declaration probe: gates the
    // in-app Install button; never shows a dialog by itself
    final canInstall = PlatformU.isAndroid && await ApkInstaller.isSupported();
    return showDialog(
      context: kAppKey.currentContext!,
      useRootNavigator: false,
      builder: (context) {
        return AlertDialog(
          title: Text('v${detail.release.version.versionString}'),
          content: Text(detail.release.body),
          scrollable: true,
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: Text(S.current.cancel),
            ),
            TextButton(
              onPressed: () {
                if (PlatformU.isMacOS) {
                  Navigator.pop(context, false);
                  launch('$kProjectHomepage/releases/tag/${detail.release.version.tag}', external: true);
                } else if (PlatformU.isAndroid) {
                  launch(detail.installer.downloadUrl);
                } else {
                  Navigator.pop(context, true);
                }
              },
              child: Text(S.current.update),
            ),
            if (canInstall)
              TextButton(
                onPressed: () {
                  Navigator.pop(context, true);
                },
                child: Text(S.current.install),
              ),
          ],
        );
      },
    );
  }

  static Future<AppUpdateDetail?> check() async {
    if (_checkCmpl != null) return _checkCmpl!.future;
    _checkCmpl = Completer();
    latestAppRelease()
        .then((value) => _checkCmpl!.complete(value))
        .catchError((e, s) {
          logger.e('check app update failed', e, s);
          _checkCmpl!.complete(null);
        })
        .whenComplete(() => _checkCmpl = null);
    return _checkCmpl?.future;
  }

  static Future<void> installUpdate(AppUpdateDetail detail) async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (PlatformU.isAndroid && await ApkInstaller.isSupported()) {
      final context = kAppKey.currentContext;
      if (context != null && context.mounted) {
        var filename = detail.installer.name;
        if (!filename.toLowerCase().endsWith('.apk')) filename = '$filename.apk';
        await ApkInstaller.installFromUrl(context, url: detail.installer.downloadUrl, filename: filename);
      }
    } else {
      launch(detail.installer.downloadUrl);
    }
  }

  static Future<AppUpdateDetail?> latestAppRelease() async {
    final String suffix;
    if (PlatformU.isAndroid) {
      suffix = 'android.apk';
    } else if (PlatformU.isMacOS) {
      suffix = 'macos.dmg';
    } else if (PlatformU.isWindows) {
      suffix = 'windows.zip';
    } else if (PlatformU.isLinux) {
      suffix = 'linux.tar.gz';
    } else {
      return null;
    }
    final url = ChaldeaWorkerApi.githubReleaseUrl(
      'CielSeventh',
      'Chaldea-Advanced',
      proxy: db.settings.network.proxy.worker,
    );
    final response = await DioE().get(url);
    final detail = AppUpdateDetail.fromGitHub(response.data, suffix);
    if (detail == null) return null;
    if (!detail.release.version.canUpgradeFrom(AppInfo.advancedVersion, allowSameVersion: debugSameVersionUpgrade)) {
      return null;
    }
    db.runtimeData.releaseDetail = detail;
    return detail;
  }
}

class AppUpdateDetail {
  final _Release release;
  final _Asset installer;

  AppUpdateDetail({required this.release, required this.installer});

  static AppUpdateDetail? fromGitHub(Map data, String suffix) {
    if (data['prerelease'] != false || data['draft'] == true) return null;
    final tag = data['tag_name'];
    if (tag is! String) return null;
    final version = AdvancedVersion.tryParseTag(tag);
    if (version == null) return null;

    final filename = 'Chaldea-Advanced-$tag-$suffix';
    final url = '$kProjectHomepage/releases/download/$tag/$filename';
    for (final asset in data['assets'] as List) {
      if (asset['name'] == filename && asset['browser_download_url'] == url) {
        return AppUpdateDetail(
          release: _Release(
            version: version,
            publishedAt: DateTime.parse(data['published_at']),
            body: (data['body'] as String).replaceAll('\r\n', '\n'),
          ),
          installer: _Asset.fromJson(asset),
        );
      }
    }
    return null;
  }
}

class _Release {
  final AdvancedVersion version;
  final DateTime publishedAt;
  final String body;

  _Release({required this.version, required this.publishedAt, required this.body});
}

class _Asset {
  final String name;
  final int size;
  final String digest; // sha256:xxx
  final String browserDownloadUrl;

  _Asset({required this.name, required this.size, required this.digest, required this.browserDownloadUrl});

  String get downloadUrl => urls.first;

  String get _proxyUrlGlobal => ChaldeaWorkerApi.githubDownloadProxyUrl(browserDownloadUrl, cn: false);
  String get _proxyUrlCN => ChaldeaWorkerApi.githubDownloadProxyUrl(browserDownloadUrl, cn: true);

  String get proxyUrl {
    return db.settings.network.proxy.worker ? _proxyUrlCN : _proxyUrlGlobal;
  }

  Set<String> get urls {
    if (db.settings.network.proxy.worker) {
      return {_proxyUrlCN, _proxyUrlGlobal};
    }
    return {browserDownloadUrl, _proxyUrlGlobal, _proxyUrlCN};
  }

  factory _Asset.fromJson(Map data) {
    return _Asset(
      name: data['name'],
      size: data['size'],
      digest: data['digest'],
      browserDownloadUrl: data['browser_download_url'],
    );
  }
}
