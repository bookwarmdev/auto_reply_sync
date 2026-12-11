import 'package:signalr_netcore/signalr_client.dart';

import 'network_logger.dart';

/// Easy SignalR (`signalr_netcore`) instrumentation.
///
/// ```dart
/// final hub = HubConnectionBuilder().withUrl(url).build();
/// await SignalRNetwork.start(hub);
///
/// final result = await SignalRNetwork.invoke(
///   hub,
///   'SendMessage',
///   args: ['hello'],
/// );
///
/// SignalRNetwork.on(hub, 'ReceiveMessage', (args) {
///   // your handler — incoming call is already logged
/// });
/// ```
class SignalRNetwork {
  SignalRNetwork._();

  static String _url(HubConnection connection, {String? hubUrl}) =>
      hubUrl ?? connection.baseUrl ?? 'signalr://hub';

  /// Attach lifecycle logging (close / reconnect). Call once after build.
  static void attachLifecycle(HubConnection connection, {String? hubUrl}) {
    final url = _url(connection, hubUrl: hubUrl);
    connection.onclose(({Exception? error}) {
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'close',
        error: error,
      );
    });
    connection.onreconnecting(({Exception? error}) {
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'reconnecting',
        error: error,
      );
    });
    connection.onreconnected(({String? connectionId}) {
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'reconnected',
        result: {'connectionId': connectionId},
      );
    });
  }

  static Future<void> start(
    HubConnection connection, {
    String? hubUrl,
    bool attachLifecycleHandlers = true,
  }) async {
    final url = _url(connection, hubUrl: hubUrl);
    if (attachLifecycleHandlers) {
      attachLifecycle(connection, hubUrl: url);
    }
    final started = DateTime.now();
    try {
      await connection.start();
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'start',
        method: 'START',
        durationMs: DateTime.now().difference(started).inMilliseconds,
        result: {'connectionId': connection.connectionId},
      );
    } catch (e) {
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'start',
        method: 'START',
        durationMs: DateTime.now().difference(started).inMilliseconds,
        error: e,
      );
      rethrow;
    }
  }

  static Future<void> stop(
    HubConnection connection, {
    String? hubUrl,
  }) async {
    final url = _url(connection, hubUrl: hubUrl);
    final started = DateTime.now();
    try {
      await connection.stop();
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'stop',
        method: 'STOP',
        durationMs: DateTime.now().difference(started).inMilliseconds,
      );
    } catch (e) {
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'stop',
        method: 'STOP',
        durationMs: DateTime.now().difference(started).inMilliseconds,
        error: e,
      );
      rethrow;
    }
  }

  /// Invoke a hub method and log request/response timing.
  static Future<Object?> invoke(
    HubConnection connection,
    String methodName, {
    List<Object?>? args,
    String? hubUrl,
  }) async {
    final url = _url(connection, hubUrl: hubUrl);
    final started = DateTime.now();
    try {
      // Hub methods have no optional parameters; null must stay in place.
      final result = await (connection as dynamic).invoke(
        methodName,
        args: args ?? <Object?>[],
      );
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'invoke',
        method: methodName,
        args: args,
        result: result,
        durationMs: DateTime.now().difference(started).inMilliseconds,
      );
      return result;
    } catch (e) {
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'invoke',
        method: methodName,
        args: args,
        durationMs: DateTime.now().difference(started).inMilliseconds,
        error: e,
      );
      rethrow;
    }
  }

  /// Fire-and-forget send with logging.
  static Future<void> send(
    HubConnection connection,
    String methodName, {
    List<Object>? args,
    String? hubUrl,
  }) async {
    final url = _url(connection, hubUrl: hubUrl);
    final started = DateTime.now();
    try {
      await connection.send(methodName, args: args ?? <Object>[]);
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'send',
        method: methodName,
        args: args,
        durationMs: DateTime.now().difference(started).inMilliseconds,
      );
    } catch (e) {
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'send',
        method: methodName,
        args: args,
        durationMs: DateTime.now().difference(started).inMilliseconds,
        error: e,
      );
      rethrow;
    }
  }

  /// Register a server→client handler and log each incoming invocation.
  static void on(
    HubConnection connection,
    String methodName,
    MethodInvocationFunc handler, {
    String? hubUrl,
  }) {
    final url = _url(connection, hubUrl: hubUrl);
    connection.on(methodName, (List<Object?>? arguments) {
      NetworkLogger.signalr(
        hubUrl: url,
        event: 'on',
        method: methodName,
        args: arguments,
      );
      handler(arguments);
    });
  }
}
