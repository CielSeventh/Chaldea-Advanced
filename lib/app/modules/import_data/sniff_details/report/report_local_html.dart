import 'dart:async';
import 'dart:io';

import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'package:chaldea/generated/l10n.dart';
import 'package:chaldea/models/db.dart';
import 'package:chaldea/packages/logger.dart';
import 'package:chaldea/utils/url.dart';
import 'package:chaldea/widgets/widgets.dart';

class ReportLocalHtml {
  ReportLocalHtml._(this._file);

  static const _retention = Duration(days: 7);

  final File _file;

  static Future<ReportLocalHtml> write({required String tempDir, required int userId, required String html}) async {
    final directory = Directory(p.join(tempDir, 'web_report', userId.toString()));
    await directory.create(recursive: true);
    final path = p.join(directory.path, 'chaldea-report-${const Uuid().v4()}.html');
    final partial = File('$path.part');
    final File file;
    try {
      // Publish only complete HTML and give each report a stable path for browser reloads.
      await partial.writeAsString(html, flush: true);
      file = await partial.rename(path);
    } catch (_) {
      try {
        await partial.delete();
      } on FileSystemException {
        // The write may have failed before the partial file was created.
      }
      rethrow;
    }
    await _deleteExpired(directory);
    return ReportLocalHtml._(file);
  }

  // Browser tabs may still reload recent reports, so only older ones are deleted.
  static Future<void> _deleteExpired(Directory directory) async {
    final expiredBefore = DateTime.now().subtract(_retention);
    await for (final entity in directory.list(followLinks: false)) {
      final name = p.basename(entity.path);
      final isReport = name.startsWith('chaldea-report-') && (name.endsWith('.html') || name.endsWith('.html.part'));
      if (entity is! File || !isReport) continue;
      try {
        if ((await entity.lastModified()).isBefore(expiredBefore)) {
          await entity.delete();
        }
      } on FileSystemException catch (error) {
        // A file in use must not block the new report. The exception text can include the account ID.
        logger.w('Delete expired local report failed', error.runtimeType);
      }
    }
  }

  Future<bool> exists() => _file.exists();

  Future<bool> open() => openFile(_file.path);
}

class ReportLocalHtmlView extends StatefulWidget {
  const ReportLocalHtmlView({super.key, required this.userId, required this.html, required this.openOnReady});

  final int userId;
  final String html;
  final bool openOnReady;

  @override
  State<ReportLocalHtmlView> createState() => _ReportLocalHtmlViewState();
}

class _ReportLocalHtmlViewState extends State<ReportLocalHtmlView> {
  ReportLocalHtml? _snapshot;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_prepare(open: widget.openOnReady));
  }

  Future<void> _prepare({required bool open}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      var snapshot = _snapshot;
      if (snapshot == null || !await snapshot.exists()) {
        snapshot = await ReportLocalHtml.write(tempDir: db.paths.tempDir, userId: widget.userId, html: widget.html);
      }
      if (!mounted) return;
      _snapshot = snapshot;
      if (open && !await snapshot.open() && mounted) EasyLoading.showError(S.current.error);
    } catch (error, stack) {
      // File errors can include the account ID in the snapshot path.
      logger.e('Prepare local report failed', error.runtimeType, stack);
      if (mounted) EasyLoading.showError(S.current.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FilledButton.icon(
        onPressed: _busy ? null : () => _prepare(open: true),
        icon: const Icon(Icons.open_in_browser),
        label: Text(S.current.open_in_browser),
      ),
    );
  }
}
