import 'dart:io';

import 'package:flutter/material.dart';
import 'package:launch_at_startup/launch_at_startup.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import 'core/engine.dart';
import 'core/settings.dart';
import 'i18n.dart';
import 'ui/home.dart';
import 'ui/settings_screen.dart';
import 'ui/sign_in.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();
  final settings = await Settings.load();

  launchAtStartup
      .setup(appName: 'SavedSync', appPath: Platform.resolvedExecutable, args: ['--hidden']);
  settings.startWithWindows ? await launchAtStartup.enable() : await launchAtStartup.disable();

  final startHidden = args.contains('--hidden');
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(
      size: Size(440, 640),
      minimumSize: Size(400, 560),
      center: true,
      title: 'SavedSync',
      titleBarStyle: TitleBarStyle.hidden,
      backgroundColor: C.bg,
    ),
    () async {
      if (!startHidden) {
        await windowManager.show();
        await windowManager.focus();
      }
    },
  );
  await windowManager.setPreventClose(true);

  final engine = Engine(settings);
  runApp(SavedSyncApp(engine: engine));
  await engine.start();
}

class SavedSyncApp extends StatefulWidget {
  const SavedSyncApp({super.key, required this.engine});
  final Engine engine;
  @override
  State<SavedSyncApp> createState() => _SavedSyncAppState();
}

class _SavedSyncAppState extends State<SavedSyncApp> with WindowListener, TrayListener {
  bool _settingsOpen = false;
  String _trayStatus = '';
  bool _trayPaused = false;

  Engine get e => widget.engine;
  T get t => T.of;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    trayManager.addListener(this);
    e.addListener(_onEngine);
    _setupTray();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    trayManager.removeListener(this);
    e.removeListener(_onEngine);
    super.dispose();
  }

  void _onEngine() {
    if (e.step != AuthStep.ready && _settingsOpen) _settingsOpen = false;
    setState(() {});
    _updateTrayMenu();
  }

  // ------------------------------------------------------------ tray
  Future<void> _setupTray() async {
    await trayManager.setIcon('assets/tray.ico');
    await trayManager.setToolTip('SavedSync');
    await _updateTrayMenu(force: true);
  }

  String _statusText() {
    if (e.step != AuthStep.ready) return t.signInTitle;
    if (e.net == NetState.offline) return t.offline;
    if (e.paused) return t.paused;
    if (e.isActive && e.currentName.isNotEmpty) {
      final n = e.batchTotal == 0 ? 1 : e.batchTotal;
      final i = (e.batchDone + 1).clamp(1, n);
      return e.batchIsUpload ? t.sending(i, n) : t.downloading(i, n);
    }
    return t.watching;
  }

  Future<void> _updateTrayMenu({bool force = false}) async {
    final status = _statusText();
    if (!force && status == _trayStatus && e.paused == _trayPaused) return;
    _trayStatus = status;
    _trayPaused = e.paused;
    await trayManager.setContextMenu(Menu(items: [
      MenuItem(key: 'status', label: status, disabled: true),
      MenuItem.separator(),
      MenuItem(key: 'open', label: t.trayOpen),
      MenuItem(key: 'folder', label: t.trayOpenFolder),
      MenuItem(key: 'pause', label: e.paused ? t.resume : t.pause),
      MenuItem.separator(),
      MenuItem(key: 'quit', label: t.trayQuit),
    ]));
  }

  Future<void> _showWindow() async {
    await windowManager.show();
    await windowManager.focus();
  }

  Future<void> _quit() async {
    await e.shutdown();
    await trayManager.destroy();
    await windowManager.destroy();
  }

  @override
  void onTrayIconMouseDown() => _showWindow();

  @override
  void onTrayIconRightMouseDown() => trayManager.popUpContextMenu();

  @override
  void onTrayMenuItemClick(MenuItem item) {
    switch (item.key) {
      case 'open':
        _showWindow();
      case 'folder':
        openFolder(e.settings.downloadDir);
      case 'pause':
        e.togglePause();
      case 'quit':
        _quit();
    }
  }

  // ------------------------------------------------------------ window
  @override
  void onWindowClose() async {
    if (e.settings.keepInTray) {
      await windowManager.hide();
    } else {
      await _quit();
    }
  }

  // ------------------------------------------------------------ ui
  Widget _screen() {
    switch (e.step) {
      case AuthStep.loading:
        return LoadingScreen(key: const ValueKey('loading'), fatal: e.fatal);
      case AuthStep.qr:
        return QrScreen(key: const ValueKey('qr'), engine: e);
      case AuthStep.phone:
        return PhoneScreen(key: const ValueKey('phone'), engine: e);
      case AuthStep.code:
        return CodeScreen(key: const ValueKey('code'), engine: e);
      case AuthStep.password:
        return PasswordScreen(key: const ValueKey('password'), engine: e);
      case AuthStep.ready:
        return _settingsOpen
            ? SettingsScreen(
                key: const ValueKey('settings'),
                engine: e,
                onBack: () => setState(() => _settingsOpen = false))
            : HomeScreen(key: const ValueKey('home'), engine: e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SavedSync',
      theme: buildTheme(),
      home: Scaffold(
        body: Container(
          decoration: BoxDecoration(border: Border.all(color: C.border)),
          child: Column(children: [
            TitleBar(
              onSettings: e.step == AuthStep.ready && !_settingsOpen
                  ? () => setState(() => _settingsOpen = true)
                  : null,
            ),
            Expanded(
              // Simple fade + slide between screens (250 ms in, 150 ms out).
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                reverseDuration: const Duration(milliseconds: 150),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(anim),
                    child: child,
                  ),
                ),
                child: _screen(),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
