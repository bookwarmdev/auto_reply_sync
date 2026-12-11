import 'package:auto_reply_sync/auto_reply_sync.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    logger.clear();
    logger.configure(const LoggerConfig(enabled: true, mirrorToConsole: false));
  });

  test('NetworkLogger.signalr tags kind and stack', () {
    NetworkLogger.signalr(
      hubUrl: 'https://example.com/hub',
      event: 'invoke',
      method: 'Echo',
      args: ['ping'],
      result: 'pong',
      durationMs: 10,
    );
    final e = logger.store.entries.single;
    expect(e.isNetwork, isTrue);
    expect(e.networkKind, 'signalr');
    expect(e.properties['stack'], 'signalr');
    expect(e.httpMethod, 'ECHO');
    expect(e.requestBody, ['ping']);
    expect(e.responseBody, 'pong');
  });
}
