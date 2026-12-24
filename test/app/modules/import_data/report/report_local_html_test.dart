import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:chaldea/app/modules/import_data/sniff_details/report/report_local_html.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('chaldea_report_test');
  });

  tearDown(() => tempDir.delete(recursive: true));

  Future<File> addFile(int userId, String name, {required int daysAgo}) async {
    final file = File(p.join(tempDir.path, 'web_report', '$userId', name));
    await file.create(recursive: true);
    await file.setLastModified(DateTime.now().subtract(Duration(days: daysAgo)));
    return file;
  }

  test('새 보고서를 만들 때 같은 계정에서 7일이 지난 보고서만 지운다', () async {
    final expired = [
      await addFile(1, 'chaldea-report-old.html', daysAgo: 8),
      await addFile(1, 'chaldea-report-old.html.part', daysAgo: 8),
    ];
    final kept = [
      await addFile(1, 'chaldea-report-recent.html', daysAgo: 6),
      await addFile(1, 'chaldea-report-recent.html.part', daysAgo: 0),
      await addFile(1, 'note.html', daysAgo: 8),
      await addFile(2, 'chaldea-report-other.html', daysAgo: 8),
    ];

    final report = await ReportLocalHtml.write(tempDir: tempDir.path, userId: 1, html: '<p>report</p>');

    expect(await report.exists(), isTrue);
    for (final file in expired) {
      expect(file.existsSync(), isFalse, reason: file.path);
    }
    for (final file in kept) {
      expect(file.existsSync(), isTrue, reason: file.path);
    }
  });

  test('연속으로 만든 보고서는 서로 지우지 않는다', () async {
    final first = await ReportLocalHtml.write(tempDir: tempDir.path, userId: 1, html: 'first');
    final second = await ReportLocalHtml.write(tempDir: tempDir.path, userId: 1, html: 'second');

    expect(await first.exists(), isTrue);
    expect(await second.exists(), isTrue);
    final files = Directory(p.join(tempDir.path, 'web_report', '1')).listSync().whereType<File>();
    expect(files.map((file) => file.readAsStringSync()), unorderedEquals(['first', 'second']));
  });
}
