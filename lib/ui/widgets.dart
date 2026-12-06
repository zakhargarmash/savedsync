import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../i18n.dart';
import 'theme.dart';

/// Custom title bar: drag area, app name, optional settings, minimize, close.
class TitleBar extends StatelessWidget {
  const TitleBar({super.key, this.onSettings});
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final t = T.of;
    return SizedBox(
      height: 40,
      child: Row(children: [
        Expanded(
          child: DragToMoveArea(
            child: Container(
              color: Colors.transparent,
              padding: const EdgeInsets.only(left: 16),
              height: 40,
              child: Row(children: [
                Image.asset('assets/app_icon.png', width: 18, height: 18),
                const SizedBox(width: 8),
                Text(t.appName, style: ts(13, w: FontWeight.w500, c: C.text2)),
              ]),
            ),
          ),
        ),
        if (onSettings != null)
          IconBtn(icon: Icons.settings_outlined, label: t.settings, onTap: onSettings!, size: 18),
        _Caption(icon: Icons.remove, label: t.minimize, onTap: () => windowManager.minimize()),
        _Caption(
            icon: Icons.close, label: t.close, onTap: () => windowManager.close(), danger: true),
      ]),
    );
  }
}

class _Caption extends StatefulWidget {
  const _Caption(
      {required this.icon, required this.label, required this.onTap, this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  @override
  State<_Caption> createState() => _CaptionState();
}

class _CaptionState extends State<_Caption> {
  bool hover = false;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: widget.label,
        child: MouseRegion(
          onEnter: (_) => setState(() => hover = true),
          onExit: (_) => setState(() => hover = false),
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 100),
              width: 46,
              height: 40,
              color: hover
                  ? (widget.danger ? const Color(0xFFC42B1C) : C.surface)
                  : Colors.transparent,
              child: Icon(widget.icon,
                  size: 14, color: hover && widget.danger ? Colors.white : C.text2),
            ),
          ),
        ),
      );
}

class IconBtn extends StatelessWidget {
  const IconBtn(
      {super.key,
      required this.icon,
      required this.label,
      required this.onTap,
      this.size = 20,
      this.color = C.text2});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: SizedBox(width: 40, height: 40, child: Icon(icon, size: size, color: color)),
          ),
        ),
      );
}

/// 32 px outlined button used for Pause / Retry / Change / Sign out.
class SmallButton extends StatelessWidget {
  const SmallButton(this.label, {super.key, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8), side: const BorderSide(color: C.border)),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Text(label, style: ts(13, w: FontWeight.w500)),
          ),
        ),
      );
}

/// 44 px full-width button. Filled = accent, otherwise outlined.
class WideButton extends StatelessWidget {
  const WideButton(this.label, {super.key, required this.onTap, this.filled = false});
  final String label;
  final VoidCallback? onTap;
  final bool filled;
  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final bg = filled ? (enabled ? C.accent : C.surface2) : Colors.transparent;
    final fg = filled ? (enabled ? C.onAccent : C.text3) : C.text;
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: filled ? BorderSide.none : const BorderSide(color: C.border)),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          child: Text(label, style: ts(14, w: FontWeight.w500, c: fg)),
        ),
      ),
    );
  }
}

class Overline extends StatelessWidget {
  const Overline(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
        child: Text(text.toUpperCase(),
            style: ts(11, w: FontWeight.w600, c: C.text3).copyWith(letterSpacing: 0.9)),
      );
}

/// Header row of inner screens: back arrow + title on one line.
class BackHeader extends StatelessWidget {
  const BackHeader(this.title, {super.key, required this.onBack, this.size = 20});
  final String title;
  final VoidCallback onBack;
  final double size;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 24, 4),
        child: Row(children: [
          IconBtn(
              icon: Icons.arrow_back_ios_new,
              label: T.of.back,
              onTap: onBack,
              size: 18,
              color: C.text),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: ts(size, w: FontWeight.w600, h: 1.3))),
        ]),
      );
}

class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Semantics(
        toggled: value,
        child: GestureDetector(
          onTap: () => onChanged(!value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: 40,
            height: 22,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
                color: value ? C.accent : C.border, borderRadius: BorderRadius.circular(11)),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                    color: value ? C.onAccent : C.text2, borderRadius: BorderRadius.circular(8))),
          ),
        ),
      );
}

class AppField extends StatelessWidget {
  const AppField(
      {super.key,
      required this.controller,
      required this.label,
      this.hint,
      this.obscure = false,
      this.onSubmit,
      this.keyboard});
  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool obscure;
  final ValueChanged<String>? onSubmit;
  final TextInputType? keyboard;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: ts(12, w: FontWeight.w500, c: C.text2)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          autofocus: true,
          obscureText: obscure,
          keyboardType: keyboard,
          onSubmitted: onSubmit,
          style: ts(16),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: ts(16, c: C.text3),
            filled: true,
            fillColor: C.surface,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: C.border)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: C.accent, width: 2)),
          ),
        ),
      ]);
}

class ErrorLine extends StatelessWidget {
  const ErrorLine(this.text, {super.key});
  final String? text;
  @override
  Widget build(BuildContext context) => text == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 8), child: Text(text!, style: ts(13, c: C.error)));
}
