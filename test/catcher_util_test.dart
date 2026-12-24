import 'dart:io';

import 'package:catcher_2/catcher_2.dart';
import 'package:catcher_2/model/platform_type.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chaldea/utils/catcher/catcher_util.dart';

class _CountingHttpOverrides extends HttpOverrides {
  int clientCount = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clientCount += 1;
    throw StateError('network is not allowed');
  }
}

void main() {
  const fakeSecret = 'fake-auth-key-0000';

  Report createReport() {
    return Report(
      Exception('synthetic error $fakeSecret'),
      StackTrace.current,
      DateTime(2026),
      {},
      {},
      {},
      null,
      PlatformType.linux,
      null,
    );
  }

  test('오류는 기기 안의 로그 파일에만 기록한다', () async {
    final tempDir = await Directory.systemTemp.createTemp('chaldea_catcher_test');
    addTearDown(() => tempDir.delete(recursive: true));
    final logFile = File('${tempDir.path}/crash.log');
    final httpOverrides = _CountingHttpOverrides();
    final options = CatcherUtil.getOptions(logPath: logFile.path);
    expect(options.handlers, hasLength(2));
    expect(options.handlerTimeout, 5000);

    await HttpOverrides.runWithHttpOverrides(() async {
      for (final handler in options.handlers) {
        handler.logger = Catcher2Logger();
        expect(await handler.handle(createReport(), null), isTrue);
      }
    }, httpOverrides);

    expect(logFile.readAsStringSync(), contains(fakeSecret));
    expect(httpOverrides.clientCount, 0);
    expect(tempDir.listSync(recursive: true).map((file) => file.path), [logFile.path]);
  });

  test('로그 파일을 준비하지 못하면 콘솔에만 출력한다', () async {
    final options = CatcherUtil.getOptions();
    expect(options.handlers, hasLength(1));
    final handler = options.handlers.single;
    handler.logger = Catcher2Logger();
    expect(await handler.handle(createReport(), null), isTrue);
  });
}
