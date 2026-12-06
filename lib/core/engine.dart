import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:watcher/watcher.dart';

import '../i18n.dart';
import '../td/td_client.dart';
import 'settings.dart';

/// Telegram app credentials from https://my.telegram.org — passed at build time:
/// flutter build windows --dart-define=TG_API_ID=123 --dart-define=TG_API_HASH=abc
const _apiId = int.fromEnvironment('TG_API_ID');
const _apiHash = String.fromEnvironment('TG_API_HASH');

enum AuthStep { loading, qr, phone, code, password, ready }

enum NetState { online, offline }

class _DownloadJob {
  _DownloadJob(this.messageId, this.file, this.name);
  final int messageId;
  final TdObject file;
  final String name;
}

class _UploadJob {
  _UploadJob(this.path);
  final String path;
}

/// The whole app logic: sign-in, downloading from Saved Messages, sending the
/// outbox folder. UI only reads its fields and calls its methods.
class Engine extends ChangeNotifier {
  Engine(this.settings);
  final Settings settings;
  final t = T.of;

  TdClient? _td;
  StreamSubscription<TdObject>? _sub;

  // ---- sign-in state
  AuthStep step = AuthStep.loading;
  String qrLink = '';
  String phoneShown = '';
  int codeLength = 5;
  String passwordHint = '';
  String? authError;
  String accountName = '';
  String accountPhone = '';

  // ---- sync state
  NetState net = NetState.online;
  bool paused = false;
  int _myId = 0;
  int get _chatId => _myId;
  final _downloads = Queue<_DownloadJob>();
  final _uploads = Queue<_UploadJob>();
  bool _busy = false;
  int batchTotal = 0, batchDone = 0;
  bool batchIsUpload = false;
  String currentName = '';
  int currentSize = 0, currentDone = 0;
  double speed = 0; // bytes per second
  int _queuedBytes = 0;
  int _maxSeenId = 0;
  final Map<int, String> _sendingPaths = {}; // temporary message id -> local path
  StreamSubscription<WatchEvent>? _watch;
  Timer? _offlineTimer;
  DateTime _lastTick = DateTime.now();
  int _lastBytes = 0;
  int _currentFileId = 0;

  List<RecentItem> get recent => settings.recent;
  bool get isActive => _busy && !paused;

  int get etaSeconds =>
      speed <= 0 ? 0 : ((currentSize - currentDone + _queuedBytes) / speed).round();

  // ================================================================ start
  /// Set when SavedSync can't run at all (missing keys or tdjson.dll).
  String? fatal;

  Future<void> start() async {
    if (_apiId == 0 || _apiHash.isEmpty) {
      fatal = 'Built without Telegram API keys (TG_API_ID / TG_API_HASH). See README → Building.';
      notifyListeners();
      return;
    }
    try {
      _td = await TdClient.start();
    } catch (e) {
      fatal = 'tdjson.dll not found next to SavedSync.exe. See README → Building.\n$e';
      notifyListeners();
      return;
    }
    _sub = _td!.updates.listen(_onUpdate);
  }

  Future<void> _restart() async {
    _td?.dispose();
    await _sub?.cancel();
    // Let the old receiver leave td_receive before a new one starts.
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    await _watch?.cancel();
    _downloads.clear();
    _uploads.clear();
    _busy = false;
    step = AuthStep.loading;
    notifyListeners();
    await start();
  }

  void _onUpdate(TdObject u) {
    switch (u['@type']) {
      case 'updateAuthorizationState':
        _onAuth(u['authorization_state'] as TdObject);
      case 'updateConnectionState':
        _onConnection(u['state'] as TdObject);
      case 'updateNewMessage':
        _onNewMessage(u['message'] as TdObject);
      case 'updateFile':
        _onFile(u['file'] as TdObject);
      case 'updateMessageSendSucceeded':
        _onSent(u['old_message_id'] as int, u['message'] as TdObject);
      case 'updateMessageSendFailed':
        _onSendFailed(u['old_message_id'] as int);
    }
  }

  // ================================================================ auth
  Future<void> _onAuth(TdObject s) async {
    authError = null;
    switch (s['@type']) {
      case 'authorizationStateWaitTdlibParameters':
        final dir = await getApplicationSupportDirectory();
        _td!.send({
          '@type': 'setTdlibParameters',
          'use_test_dc': false,
          'database_directory': p.join(dir.path, 'tdlib'),
          'files_directory': p.join(dir.path, 'tdlib_files'),
          'database_encryption_key': '',
          'use_file_database': true,
          'use_chat_info_database': true,
          'use_message_database': false,
          'use_secret_chats': false,
          'api_id': _apiId,
          'api_hash': _apiHash,
          'system_language_code': t.ru ? 'ru' : 'en',
          'device_model': 'Windows PC',
          'system_version': Platform.operatingSystemVersion,
          'application_version': '0.1.0',
        });
      case 'authorizationStateWaitPhoneNumber':
        // QR first, like Telegram Desktop.
        if (step != AuthStep.phone) {
          _td!.send({'@type': 'requestQrCodeAuthentication', 'other_user_ids': []});
        }
      case 'authorizationStateWaitOtherDeviceConfirmation':
        qrLink = s['link'] as String; // refreshes every ~30 s
        if (step != AuthStep.phone) step = AuthStep.qr;
      case 'authorizationStateWaitCode':
        final info = s['code_info'] as TdObject;
        phoneShown = _maskPhone(info['phone_number'] as String? ?? '');
        codeLength = ((info['type'] as TdObject?)?['length'] as int?) ?? 5;
        step = AuthStep.code;
      case 'authorizationStateWaitPassword':
        passwordHint = s['password_hint'] as String? ?? '';
        step = AuthStep.password;
      case 'authorizationStateReady':
        await _onReady();
      case 'authorizationStateClosed':
        await _restart();
        return;
      default:
        break; // loggingOut, closing, waitRegistration etc.
    }
    notifyListeners();
  }

  static String _maskPhone(String raw) {
    final d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.length < 6) return '+$d';
    return '+${d.substring(0, 1)} ${d[1]}•• ••• ••${d.substring(d.length - 2)}';
  }

  void usePhone() {
    step = AuthStep.phone;
    authError = null;
    notifyListeners();
  }

  void useQr() {
    authError = null;
    step = qrLink.isEmpty ? AuthStep.loading : AuthStep.qr;
    notifyListeners();
    // Fails harmlessly if a QR request is already pending.
    _td!.call({'@type': 'requestQrCodeAuthentication', 'other_user_ids': []}).catchError(
        (_) => <String, dynamic>{});
  }

  Future<void> submitPhone(String phone) async {
    try {
      await _td!.call({'@type': 'setAuthenticationPhoneNumber', 'phone_number': phone});
    } on TdError catch (e) {
      authError = e.message;
      notifyListeners();
    }
  }

  Future<void> submitCode(String code) async {
    try {
      await _td!.call({'@type': 'checkAuthenticationCode', 'code': code});
    } on TdError {
      authError = t.wrongCode;
      notifyListeners();
    }
  }

  Future<void> submitPassword(String password) async {
    try {
      await _td!.call({'@type': 'checkAuthenticationPassword', 'password': password});
    } on TdError {
      authError = t.wrongPassword;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    settings.lastHandledId = 0;
    _td!.send({'@type': 'logOut'});
  }

  // ================================================================ ready
  Future<void> _onReady() async {
    final me = await _td!.call({'@type': 'getMe'});
    _myId = me['id'] as int;
    accountName = [me['first_name'], me['last_name']]
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .join(' ');
    accountPhone = _maskPhone(me['phone_number'] as String? ?? '');
    await _td!.call({'@type': 'createPrivateChat', 'user_id': _myId, 'force': false});
    step = AuthStep.ready;
    notifyListeners();
    await _ensureFolders();
    await _catchUp();
    _startOutboxWatch();
  }

  Future<void> _ensureFolders() async {
    await Directory(settings.downloadDir).create(recursive: true);
    await Directory(settings.outboxDir).create(recursive: true);
  }

  /// Picks up files sent to Saved Messages while SavedSync was not running.
  Future<void> _catchUp() async {
    final last = settings.lastHandledId;
    if (last == 0) {
      // First run: start from now, don't download the whole history.
      final h = await _history(0, 1);
      final newest = h.isEmpty ? 1 : h.first['id'] as int;
      settings.lastHandledId = newest;
      _maxSeenId = newest;
      return;
    }
    final found = <TdObject>[];
    var from = 0;
    while (true) {
      final page = await _history(from, 100);
      if (page.isEmpty) break;
      var reached = false;
      for (final m in page) {
        if ((m['id'] as int) <= last) {
          reached = true;
          break;
        }
        found.add(m);
      }
      if (reached || page.length < 2) break;
      from = page.last['id'] as int;
    }
    _maxSeenId = last;
    for (final m in found.reversed) {
      _consider(m);
    }
    _drainIfIdle();
  }

  Future<List<TdObject>> _history(int fromId, int limit) async {
    final r = await _td!.call({
      '@type': 'getChatHistory',
      'chat_id': _chatId,
      'from_message_id': fromId,
      'offset': 0,
      'limit': limit,
      'only_local': false,
    });
    return (r['messages'] as List).whereType<TdObject>().toList();
  }

  // ================================================================ downloads
  void _onNewMessage(TdObject m) {
    if (step != AuthStep.ready || m['chat_id'] != _chatId) return;
    if (m['sending_state'] != null) return; // our own message still on its way
    _consider(m);
    _drainIfIdle();
  }

  void _consider(TdObject m) {
    final id = m['id'] as int;
    if (id > _maxSeenId) _maxSeenId = id;
    if (id <= settings.lastHandledId || settings.sentIds.contains(id)) return;
    final job = _jobFor(m);
    if (job == null) return;
    _downloads.add(job);
    _queuedBytes += _fileSize(job.file);
    if (!_busy) {
      batchTotal = 0;
      batchDone = 0;
    }
    batchTotal++;
    notifyListeners();
  }

  static int _fileSize(TdObject f) =>
      (f['size'] as int? ?? 0) > 0 ? f['size'] as int : f['expected_size'] as int? ?? 0;

  _DownloadJob? _jobFor(TdObject m) {
    final c = m['content'] as TdObject;
    final id = m['id'] as int;
    final date = DateTime.fromMillisecondsSinceEpoch((m['date'] as int) * 1000);
    String stamp() =>
        '${date.year}${_two(date.month)}${_two(date.day)}_${_two(date.hour)}${_two(date.minute)}${_two(date.second)}';
    TdObject? file;
    String? name;
    switch (c['@type']) {
      case 'messagePhoto':
        final sizes = ((c['photo'] as TdObject)['sizes'] as List).whereType<TdObject>().toList()
          ..sort((a, b) => ((a['width'] as int) * (a['height'] as int))
              .compareTo((b['width'] as int) * (b['height'] as int)));
        if (sizes.isEmpty) return null;
        file = sizes.last['photo'] as TdObject;
        name = 'IMG_${stamp()}_$id.jpg';
      case 'messageVideo':
        file = (c['video'] as TdObject)['video'] as TdObject;
        name = (c['video'] as TdObject)['file_name'] as String?;
        if (name == null || name.isEmpty) name = 'VID_${stamp()}_$id.mp4';
      case 'messageDocument':
        file = (c['document'] as TdObject)['document'] as TdObject;
        name = (c['document'] as TdObject)['file_name'] as String?;
      case 'messageAudio':
        file = (c['audio'] as TdObject)['audio'] as TdObject;
        name = (c['audio'] as TdObject)['file_name'] as String?;
      case 'messageAnimation':
        file = (c['animation'] as TdObject)['animation'] as TdObject;
        name = (c['animation'] as TdObject)['file_name'] as String?;
      case 'messageVoiceNote':
        file = (c['voice_note'] as TdObject)['voice'] as TdObject;
        name = 'VOICE_${stamp()}_$id.ogg';
      case 'messageVideoNote':
        file = (c['video_note'] as TdObject)['video'] as TdObject;
        name = 'ROUND_${stamp()}_$id.mp4';
      default:
        return null; // texts, links, stickers: left alone
    }
    if (name == null || name.isEmpty) name = 'FILE_${stamp()}_$id';
    return _DownloadJob(id, file, _safeName(name));
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
  static String _safeName(String n) => n.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');

  void _drainIfIdle() {
    if (!_busy && !paused) _drain();
  }

  Future<void> _drain() async {
    _busy = true;
    while (!paused && (_downloads.isNotEmpty || _uploads.isNotEmpty)) {
      if (_downloads.isNotEmpty) {
        batchIsUpload = false;
        final job = _downloads.removeFirst();
        _queuedBytes -= _fileSize(job.file);
        await _download(job);
      } else {
        if (!batchIsUpload) {
          batchIsUpload = true;
          batchDone = 0;
          batchTotal = _uploads.length;
        }
        await _upload(_uploads.removeFirst());
      }
      batchDone++;
      notifyListeners();
    }
    _busy = false;
    if (_downloads.isEmpty && !paused && _maxSeenId > settings.lastHandledId) {
      settings.lastHandledId = _maxSeenId;
    }
    currentName = '';
    speed = 0;
    notifyListeners();
  }

  Future<void> _download(_DownloadJob job) async {
    currentName = job.name;
    _currentFileId = job.file['id'] as int;
    currentSize = _fileSize(job.file);
    currentDone = 0;
    _lastBytes = 0;
    _lastTick = DateTime.now();
    notifyListeners();
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final f = await _td!.call({
          '@type': 'downloadFile',
          'file_id': job.file['id'],
          'priority': 1,
          'offset': 0,
          'limit': 0,
          'synchronous': true,
        });
        final local = f['local'] as TdObject;
        final src = File(local['path'] as String);
        final dest = _unique(p.join(settings.downloadDir, job.name));
        await src.copy(dest);
        _td!.send({'@type': 'deleteFile', 'file_id': job.file['id']}); // free TDLib cache
        settings.addRecent(RecentItem(
            name: p.basename(dest),
            size: await File(dest).length(),
            at: DateTime.now(),
            toPhone: false));
        if (settings.deleteAfterDownload) {
          await _td!.call({
            '@type': 'deleteMessages',
            'chat_id': _chatId,
            'message_ids': [job.messageId],
            'revoke': true,
          });
        }
        return;
      } catch (e) {
        debugPrint('download ${job.name} failed: $e');
        await Future<void>.delayed(Duration(seconds: 5 * (attempt + 1)));
      }
    }
  }

  static String _unique(String path) {
    if (!File(path).existsSync()) return path;
    final dir = p.dirname(path), base = p.basenameWithoutExtension(path), ext = p.extension(path);
    for (var i = 2;; i++) {
      final c = p.join(dir, '$base ($i)$ext');
      if (!File(c).existsSync()) return c;
    }
  }

  void _onFile(TdObject f) {
    if (currentName.isEmpty || f['id'] != _currentFileId) return;
    final local = f['local'] as TdObject;
    final remote = f['remote'] as TdObject;
    final done = batchIsUpload ? remote['uploaded_size'] as int : local['downloaded_size'] as int;
    final now = DateTime.now();
    final dt = now.difference(_lastTick).inMilliseconds;
    if (dt > 700) {
      final inst = (done - _lastBytes) * 1000 / dt;
      speed = speed == 0 ? inst : speed * 0.7 + inst * 0.3;
      _lastTick = now;
      _lastBytes = done;
    }
    currentDone = done;
    notifyListeners();
  }

  // ================================================================ uploads
  void _startOutboxWatch() {
    _watch?.cancel();
    final dir = Directory(settings.outboxDir);
    for (final e in dir.listSync().whereType<File>()) {
      _queueUpload(e.path);
    }
    _watch = DirectoryWatcher(dir.path).events.listen((ev) {
      if (ev.type == ChangeType.ADD && p.dirname(ev.path) == p.normalize(dir.path)) {
        _queueUpload(ev.path);
      }
    });
  }

  static bool _ignored(String path) {
    final n = p.basename(path).toLowerCase();
    return n.startsWith('~\$') ||
        n.startsWith('.') ||
        n == 'desktop.ini' ||
        n == 'thumbs.db' ||
        n.endsWith('.tmp') ||
        n.endsWith('.crdownload') ||
        n.endsWith('.part');
  }

  Future<void> _queueUpload(String path) async {
    if (_ignored(path) ||
        _uploads.any((j) => j.path == path) ||
        _sendingPaths.containsValue(path)) {
      return;
    }
    // Wait until the file stops growing (it may still be copying).
    var last = -1;
    for (var i = 0; i < 60; i++) {
      final f = File(path);
      if (!f.existsSync()) return;
      final len = f.lengthSync();
      if (len == last && len > 0) break;
      last = len;
      await Future<void>.delayed(const Duration(milliseconds: 800));
    }
    _uploads.add(_UploadJob(path));
    if (batchIsUpload && _busy) batchTotal++;
    notifyListeners();
    _drainIfIdle();
  }

  final Map<int, Completer<bool>> _sendWaiters = {};

  Future<void> _upload(_UploadJob job) async {
    currentName = p.basename(job.path);
    currentSize = File(job.path).existsSync() ? File(job.path).lengthSync() : 0;
    currentDone = 0;
    _lastBytes = 0;
    _lastTick = DateTime.now();
    notifyListeners();
    try {
      final tmp = await _td!.call({
        '@type': 'sendMessage',
        'chat_id': _chatId,
        'input_message_content': {
          '@type': 'inputMessageDocument',
          'document': {'@type': 'inputFileLocal', 'path': job.path},
          'disable_content_type_detection': false,
        },
      });
      final tmpId = tmp['id'] as int;
      _currentFileId = (((tmp['content'] as TdObject)['document'] as TdObject)['document']
          as TdObject)['id'] as int;
      _sendingPaths[tmpId] = job.path;
      final c = Completer<bool>();
      _sendWaiters[tmpId] = c;
      await c.future; // finished by updateMessageSendSucceeded / Failed
    } catch (e) {
      debugPrint('upload ${job.path} failed: $e');
    }
  }

  void _onSent(int oldId, TdObject m) {
    final path = _sendingPaths.remove(oldId);
    if (path == null) return;
    settings.addSentId(m['id'] as int);
    final size = File(path).existsSync() ? File(path).lengthSync() : 0;
    settings.addRecent(
        RecentItem(name: p.basename(path), size: size, at: DateTime.now(), toPhone: true));
    // Move the file out of the way so it is not sent twice.
    try {
      final sent = Directory(p.join(settings.outboxDir, t.sentSubfolder))..createSync();
      File(path).renameSync(_unique(p.join(sent.path, p.basename(path))));
    } catch (_) {}
    _sendWaiters.remove(oldId)?.complete(true);
  }

  void _onSendFailed(int oldId) {
    _sendingPaths.remove(oldId);
    _sendWaiters.remove(oldId)?.complete(false);
  }

  // ================================================================ network & controls
  void _onConnection(TdObject s) {
    final ok = s['@type'] == 'connectionStateReady' || s['@type'] == 'connectionStateUpdating';
    _offlineTimer?.cancel();
    if (ok) {
      net = NetState.online;
      notifyListeners();
    } else {
      // Don't flash the error for short reconnects.
      _offlineTimer = Timer(const Duration(seconds: 4), () {
        net = NetState.offline;
        notifyListeners();
      });
    }
  }

  void retryNow() => _td?.send({
        '@type': 'setNetworkType',
        'type': {'@type': 'networkTypeOther'}
      });

  void togglePause() {
    paused = !paused;
    notifyListeners();
    _drainIfIdle();
  }

  Future<void> changeDownloadDir(String dir) async {
    settings.downloadDir = dir;
    await _ensureFolders();
    notifyListeners();
  }

  Future<void> changeOutboxDir(String dir) async {
    settings.outboxDir = dir;
    await _ensureFolders();
    if (step == AuthStep.ready) _startOutboxWatch();
    notifyListeners();
  }

  void setDeleteAfter(bool v) {
    settings.deleteAfterDownload = v;
    notifyListeners();
  }

  void refresh() => notifyListeners();

  Future<void> shutdown() async {
    await _watch?.cancel();
    await _td?.close();
  }
}
