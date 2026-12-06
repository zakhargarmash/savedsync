import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/settings.dart';
import '../i18n.dart';
import 'theme.dart';
import 'widgets.dart';

void openFolder(String path) => Process.run('explorer', [path]);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.engine});
  final Engine engine;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _tick; // keeps "5 min ago" fresh
  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.engine;
    final t = T.of;
    final recent = e.recent;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 0), child: StatusCard(engine: e)),
      const SizedBox(height: 8),
      FolderRow(
          icon: Icons.south_rounded,
          title: t.fromTelegram,
          path: _short(e.settings.downloadDir),
          onTap: () => openFolder(e.settings.downloadDir)),
      FolderRow(
          icon: Icons.north_rounded,
          title: t.toPhone,
          path: '${_short(e.settings.outboxDir)} · ${t.dropHere}',
          onTap: () => openFolder(e.settings.outboxDir)),
      if (recent.isEmpty)
        const Expanded(child: _EmptyState())
      else ...[
        Padding(padding: const EdgeInsets.only(top: 4), child: Overline(t.recent)),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: recent.length,
            itemBuilder: (_, i) => RecentRow(item: recent[i]),
          ),
        ),
      ],
    ]);
  }

  /// "C:\Users\me\Documents\From phone" -> "Documents\From phone"
  static String _short(String path) {
    final home = Platform.environment['USERPROFILE'];
    if (home != null && path.toLowerCase().startsWith(home.toLowerCase())) {
      return path.substring(home.length + 1);
    }
    return path;
  }
}

class StatusCard extends StatelessWidget {
  const StatusCard({super.key, required this.engine});
  final Engine engine;

  @override
  Widget build(BuildContext context) {
    final e = engine;
    final t = T.of;
    Widget child;
    if (e.net == NetState.offline) {
      child = _row(
        leading: const Icon(Icons.error_outline_rounded, color: C.error, size: 22),
        title: t.offline,
        sub: t.offlineSub,
        action: SmallButton(t.retry, onTap: e.retryNow),
      );
    } else if (e.paused) {
      child = _row(
        leading: _dot(C.text3),
        title: t.paused,
        sub: t.pausedSub,
        action: SmallButton(t.resume, onTap: e.togglePause),
      );
    } else if (e.isActive && e.currentName.isNotEmpty) {
      final i = (e.batchDone + 1).clamp(1, e.batchTotal == 0 ? 1 : e.batchTotal);
      final n = e.batchTotal == 0 ? 1 : e.batchTotal;
      final parts = <String>[e.currentName];
      if (e.speed > 0) parts.add('${t.size(e.speed.round())}/s');
      if (e.etaSeconds > 20) parts.add('${t.eta} ${_eta(e.etaSeconds)}');
      final fileShare = e.currentSize > 0 ? e.currentDone / e.currentSize : 0.0;
      final progress = ((i - 1) + fileShare) / n;
      child = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _row(
          title: e.batchIsUpload ? t.sending(i, n) : t.downloading(i, n),
          sub: parts.join(' · '),
          action: SmallButton(t.pause, onTap: e.togglePause),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: progress.clamp(0, 1)),
            duration: const Duration(milliseconds: 250),
            builder: (_, v, __) => LinearProgressIndicator(
                value: v, minHeight: 6, backgroundColor: C.border, color: C.accent),
          ),
        ),
      ]);
    } else {
      child = _row(leading: _dot(C.accent), title: t.watching, sub: t.watchingSub);
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(12)),
      child: AnimatedSize(duration: const Duration(milliseconds: 200), child: child),
    );
  }

  static String _eta(int s) {
    final t = T.of;
    if (s < 90) return t.ru ? 'минута' : 'a minute';
    final m = (s / 60).round();
    if (m < 60) return t.ru ? '$m мин' : '$m min';
    return t.ru ? '${(m / 60).round()} ч' : '${(m / 60).round()} h';
  }

  static Widget _dot(Color c) =>
      Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle));

  Widget _row({Widget? leading, required String title, required String sub, Widget? action}) =>
      Row(children: [
        if (leading != null) ...[leading, const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ts(18, w: FontWeight.w600, h: 1.35)),
            Text(sub,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, c: C.text2, h: 1.35)),
          ]),
        ),
        if (action != null) ...[const SizedBox(width: 12), action],
      ]);
}

class FolderRow extends StatelessWidget {
  const FolderRow(
      {super.key,
      required this.icon,
      required this.title,
      required this.path,
      required this.onTap});
  final IconData icon;
  final String title;
  final String path;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration:
                      BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, size: 18, color: C.accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: ts(14, w: FontWeight.w500, h: 1.4)),
                    Text(path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ts(12, c: C.text2, h: 1.35)),
                  ]),
                ),
                const SizedBox(width: 12),
                Text(T.of.open, style: ts(12, c: C.text2)),
              ]),
            ),
          ),
        ),
      );
}

class RecentRow extends StatelessWidget {
  const RecentRow({super.key, required this.item});
  final RecentItem item;

  static const _images = {'.jpg', '.jpeg', '.png', '.webp', '.heic', '.gif'};
  static const _videos = {'.mp4', '.mov', '.mkv', '.avi', '.webm'};

  @override
  Widget build(BuildContext context) {
    final t = T.of;
    final ext = item.name.contains('.')
        ? item.name.substring(item.name.lastIndexOf('.')).toLowerCase()
        : '';
    final icon = _images.contains(ext)
        ? Icons.image_outlined
        : _videos.contains(ext)
            ? Icons.movie_outlined
            : Icons.description_outlined;
    return SizedBox(
      height: 48,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(6)),
            child: Icon(icon, size: 18, color: C.text2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, h: 1.35)),
                  Text('${t.size(item.size)} · ${_ago(item.at)}',
                      style: ts(12, c: C.text2, h: 1.35)),
                ]),
          ),
          Tooltip(
            message: item.toPhone ? t.sentToPhone : t.downloaded,
            child: Icon(item.toPhone ? Icons.north_rounded : Icons.south_rounded,
                size: 16, color: C.text3),
          ),
        ]),
      ),
    );
  }

  static String _ago(DateTime at) {
    final t = T.of;
    final d = DateTime.now().difference(at);
    if (d.inMinutes < 1) return t.justNow;
    if (d.inMinutes < 60) return t.minAgo(d.inMinutes);
    if (d.inHours < 24) return t.hAgo(d.inHours);
    return '${at.day.toString().padLeft(2, '0')}.${at.month.toString().padLeft(2, '0')}';
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) {
    final t = T.of;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.bookmark_border_rounded, size: 40, color: C.text3),
          const SizedBox(height: 8),
          Text(t.emptyTitle,
              textAlign: TextAlign.center, style: ts(15, w: FontWeight.w600, h: 1.45)),
          const SizedBox(height: 8),
          Text(t.emptySub, textAlign: TextAlign.center, style: ts(13, c: C.text2, h: 1.5)),
        ]),
      ),
    );
  }
}
