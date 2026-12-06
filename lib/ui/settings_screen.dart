import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:launch_at_startup/launch_at_startup.dart';

import '../core/engine.dart';
import '../i18n.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.engine, required this.onBack});
  final Engine engine;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final t = T.of;
    final s = engine.settings;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BackHeader(t.settings, onBack: onBack),
      Expanded(
        child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
          Overline(t.folders),
          _FolderSetting(
              label: t.saveTo,
              path: s.downloadDir,
              onPick: () async {
                final d = await getDirectoryPath(initialDirectory: s.downloadDir);
                if (d != null) await engine.changeDownloadDir(d);
              }),
          _FolderSetting(
              label: t.sendFrom,
              path: s.outboxDir,
              onPick: () async {
                final d = await getDirectoryPath(initialDirectory: s.outboxDir);
                if (d != null) await engine.changeOutboxDir(d);
              }),
          Overline(t.telegram),
          _Toggle(
              label: t.deleteAfter,
              sub: t.deleteAfterSub,
              value: s.deleteAfterDownload,
              onChanged: engine.setDeleteAfter),
          Overline(t.startup),
          _Toggle(
              label: t.startWithWindows,
              value: s.startWithWindows,
              onChanged: (v) async {
                s.startWithWindows = v;
                v ? await launchAtStartup.enable() : await launchAtStartup.disable();
                engine.refresh();
              }),
          _Toggle(
              label: t.keepInTray,
              sub: t.keepInTraySub,
              value: s.keepInTray,
              onChanged: (v) {
                s.keepInTray = v;
                engine.refresh();
              }),
          Overline(t.account),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: C.surface2, shape: BoxShape.circle),
                child: Text(engine.accountName.isEmpty ? '?' : engine.accountName.characters.first,
                    style: ts(14, w: FontWeight.w600, c: C.text2)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(engine.accountName, style: ts(14, h: 1.4)),
                  Text(engine.accountPhone, style: ts(12, c: C.text2, h: 1.35)),
                ]),
              ),
              SmallButton(t.signOut, onTap: engine.signOut),
            ]),
          ),
        ]),
      ),
    ]);
  }
}

class _FolderSetting extends StatelessWidget {
  const _FolderSetting({required this.label, required this.path, required this.onPick});
  final String label;
  final String path;
  final VoidCallback onPick;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: ts(14, h: 1.4)),
              Text(path,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, c: C.text2, h: 1.35)),
            ]),
          ),
          const SizedBox(width: 12),
          SmallButton(T.of.change, onTap: onPick),
        ]),
      );
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.label, this.sub, required this.value, required this.onChanged});
  final String label;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: ts(14, h: 1.4)),
                if (sub != null) Text(sub!, style: ts(12, c: C.text2, h: 1.35)),
              ]),
            ),
            const SizedBox(width: 12),
            AppSwitch(value: value, onChanged: onChanged),
          ]),
        ),
      );
}
