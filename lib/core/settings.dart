import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../i18n.dart';

class RecentItem {
  RecentItem({required this.name, required this.size, required this.at, required this.toPhone});
  final String name;
  final int size;
  final DateTime at;
  final bool toPhone;

  Map<String, dynamic> toJson() =>
      {'n': name, 's': size, 'a': at.millisecondsSinceEpoch, 't': toPhone};
  static RecentItem fromJson(Map<String, dynamic> j) => RecentItem(
      name: j['n'] as String,
      size: j['s'] as int,
      at: DateTime.fromMillisecondsSinceEpoch(j['a'] as int),
      toPhone: j['t'] as bool);
}

/// Everything SavedSync remembers between runs.
class Settings {
  Settings._(this._p);
  final SharedPreferences _p;

  static Future<Settings> load() async => Settings._(await SharedPreferences.getInstance());

  static String get _docs => p.join(Platform.environment['USERPROFILE'] ?? '.', 'Documents');

  String get downloadDir => _p.getString('downloadDir') ?? p.join(_docs, T.of.folderFromPhone);
  set downloadDir(String v) => _p.setString('downloadDir', v);

  String get outboxDir => _p.getString('outboxDir') ?? p.join(_docs, T.of.folderToPhone);
  set outboxDir(String v) => _p.setString('outboxDir', v);

  bool get deleteAfterDownload => _p.getBool('deleteAfter') ?? false;
  set deleteAfterDownload(bool v) => _p.setBool('deleteAfter', v);

  bool get startWithWindows => _p.getBool('autostart') ?? true;
  set startWithWindows(bool v) => _p.setBool('autostart', v);

  bool get keepInTray => _p.getBool('tray') ?? true;
  set keepInTray(bool v) => _p.setBool('tray', v);

  /// Highest Saved Messages id already handled. 0 = first run: old history is skipped.
  int get lastHandledId => _p.getInt('lastHandled') ?? 0;
  set lastHandledId(int v) => _p.setInt('lastHandled', v);

  /// Ids of messages SavedSync itself sent, so they are never downloaded back.
  Set<int> get sentIds => (_p.getStringList('sentIds') ?? const []).map(int.parse).toSet();
  void addSentId(int id) {
    final l = (_p.getStringList('sentIds') ?? <String>[])..add('$id');
    _p.setStringList('sentIds', l.length > 500 ? l.sublist(l.length - 500) : l);
  }

  List<RecentItem> get recent => (_p.getStringList('recent') ?? const [])
      .map((s) => RecentItem.fromJson(jsonDecode(s) as Map<String, dynamic>))
      .toList();
  void addRecent(RecentItem item) {
    final l = [jsonEncode(item.toJson()), ...(_p.getStringList('recent') ?? <String>[])];
    _p.setStringList('recent', l.take(30).toList());
  }
}
