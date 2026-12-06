import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'td_json.dart';

typedef TdObject = Map<String, dynamic>;

class TdError implements Exception {
  TdError(this.code, this.message);
  final int code;
  final String message;
  @override
  String toString() => 'TdError($code): $message';
}

/// One TDLib client: send requests and await their answers, listen to updates.
class TdClient {
  TdClient._(this._td, this._id);

  final TdJson _td;
  final int _id;
  final _pending = <int, Completer<TdObject>>{};
  final _updates = StreamController<TdObject>.broadcast();
  int _nextExtra = 1;
  Isolate? _receiver;

  Stream<TdObject> get updates => _updates.stream;

  static Future<TdClient> start({String libPath = 'tdjson.dll'}) async {
    final td = TdJson.open(libPath);
    // Keep TDLib's own log quiet; errors only.
    td.execute(jsonEncode({'@type': 'setLogVerbosityLevel', 'new_verbosity_level': 1}));
    final client = TdClient._(td, td.createClientId());
    final port = ReceivePort();
    port.listen((msg) => client._onMessage(msg as String));
    client._receiver = await Isolate.spawn(tdReceiveLoop, [port.sendPort, libPath]);
    // Any request activates the client; this one is harmless.
    client.send({'@type': 'getOption', 'name': 'version'});
    return client;
  }

  void _onMessage(String raw) {
    final obj = jsonDecode(raw) as TdObject;
    if (obj['@client_id'] != null && obj['@client_id'] != _id) return;
    final extra = obj['@extra'];
    if (extra is int && _pending.containsKey(extra)) {
      _pending.remove(extra)!.complete(obj);
      return;
    }
    _updates.add(obj);
  }

  /// Fire and forget.
  void send(TdObject request) => _td.send(_id, jsonEncode(request));

  /// Send and wait for the answer. Throws [TdError] on `error`.
  Future<TdObject> call(TdObject request) async {
    final extra = _nextExtra++;
    final c = Completer<TdObject>();
    _pending[extra] = c;
    _td.send(_id, jsonEncode({...request, '@extra': extra}));
    final r = await c.future;
    if (r['@type'] == 'error') {
      throw TdError(r['code'] as int? ?? 0, r['message'] as String? ?? 'unknown');
    }
    return r;
  }

  /// Stops the receiver after TDLib reported authorizationStateClosed.
  void dispose() {
    _receiver?.kill(priority: Isolate.immediate);
    _receiver = null;
  }

  Future<void> close() async {
    try {
      await call({'@type': 'close'}).timeout(const Duration(seconds: 5));
    } catch (_) {}
    _receiver?.kill(priority: Isolate.immediate);
  }
}
