// Thin FFI binding to TDLib's JSON interface (tdjson.dll).
// https://core.telegram.org/tdlib/docs/td__json__client_8h.html
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

typedef _CreateClientIdC = Int32 Function();
typedef _CreateClientId = int Function();
typedef _SendC = Void Function(Int32, Pointer<Utf8>);
typedef _Send = void Function(int, Pointer<Utf8>);
typedef _ReceiveC = Pointer<Utf8> Function(Double);
typedef _Receive = Pointer<Utf8> Function(double);
typedef _ExecuteC = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _Execute = Pointer<Utf8> Function(Pointer<Utf8>);

class TdJson {
  TdJson._(DynamicLibrary lib)
      : _createClientId =
            lib.lookupFunction<_CreateClientIdC, _CreateClientId>('td_create_client_id'),
        _send = lib.lookupFunction<_SendC, _Send>('td_send'),
        _receive = lib.lookupFunction<_ReceiveC, _Receive>('td_receive'),
        _execute = lib.lookupFunction<_ExecuteC, _Execute>('td_execute');

  /// tdjson.dll must sit next to savedsync.exe (tool/setup.ps1 puts it there).
  factory TdJson.open([String path = 'tdjson.dll']) => TdJson._(DynamicLibrary.open(path));

  final _CreateClientId _createClientId;
  final _Send _send;
  final _Receive _receive;
  final _Execute _execute;

  int createClientId() => _createClientId();

  void send(int clientId, String json) {
    final p = json.toNativeUtf8();
    try {
      _send(clientId, p);
    } finally {
      malloc.free(p);
    }
  }

  String? receive(double timeoutSeconds) {
    final r = _receive(timeoutSeconds);
    return r == nullptr ? null : r.toDartString();
  }

  String? execute(String json) {
    final p = json.toNativeUtf8();
    try {
      final r = _execute(p);
      return r == nullptr ? null : r.toDartString();
    } finally {
      malloc.free(p);
    }
  }
}

/// td_receive blocks, so it runs in its own isolate and forwards every
/// incoming JSON string to the main isolate.
void tdReceiveLoop(List<Object> args) {
  final port = args[0] as SendPort;
  final path = args[1] as String;
  final td = TdJson.open(path);
  while (true) {
    final s = td.receive(1.0);
    if (s != null) port.send(s);
  }
}
