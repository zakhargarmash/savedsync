import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/engine.dart';
import '../i18n.dart';
import 'theme.dart';
import 'widgets.dart';

const _pad = EdgeInsets.fromLTRB(24, 16, 24, 24);

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key, this.fatal});
  final String? fatal;
  @override
  Widget build(BuildContext context) => fatal != null
      ? Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
              child: SelectableText(fatal!,
                  textAlign: TextAlign.center, style: ts(14, c: C.error, h: 1.5))))
      : Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: C.accent)),
            const SizedBox(height: 16),
            Text(T.of.loading, style: ts(14, c: C.text2)),
          ]),
        );
}

class QrScreen extends StatelessWidget {
  const QrScreen({super.key, required this.engine});
  final Engine engine;
  @override
  Widget build(BuildContext context) {
    final t = T.of;
    return Padding(
      padding: _pad,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.signInTitle, style: ts(24, w: FontWeight.w600, h: 1.25)),
        const SizedBox(height: 8),
        Text(t.signInSub, style: ts(14, c: C.text2, h: 1.5)),
        const SizedBox(height: 24),
        Center(
          child: Container(
            width: 200,
            height: 200,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: C.text, borderRadius: BorderRadius.circular(12)),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: QrImageView(
                key: ValueKey(engine.qrLink),
                data: engine.qrLink,
                padding: EdgeInsets.zero,
                backgroundColor: C.text,
                eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: C.bg),
                dataModuleStyle:
                    const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: C.bg),
                semanticsLabel: 'QR',
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        for (final (i, s) in [t.step1, t.step2, t.step3].indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 20, child: Text('${i + 1}.', style: ts(14, h: 1.5))),
              Expanded(child: Text(s, style: ts(14, h: 1.5))),
            ]),
          ),
        const Spacer(),
        WideButton(t.usePhone, onTap: engine.usePhone),
        const SizedBox(height: 12),
        Text(t.trustLine, textAlign: TextAlign.center, style: ts(12, c: C.text3, h: 1.5)),
      ]),
    );
  }
}

class PhoneScreen extends StatefulWidget {
  const PhoneScreen({super.key, required this.engine});
  final Engine engine;
  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  final _c = TextEditingController(text: '+');
  bool _sending = false;

  Future<void> _send() async {
    if (_c.text.replaceAll(RegExp(r'\D'), '').length < 7) return;
    setState(() => _sending = true);
    await widget.engine.submitPhone(_c.text);
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = T.of;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BackHeader(t.phoneTitle, onBack: widget.engine.useQr, size: 24),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.phoneSub, style: ts(14, c: C.text2, h: 1.5)),
            const SizedBox(height: 24),
            AppField(
                controller: _c,
                label: t.phoneLabel,
                hint: '+7 900 000 00 00',
                keyboard: TextInputType.phone,
                onSubmit: (_) => _send()),
            ErrorLine(widget.engine.authError),
            const Spacer(),
            WideButton(t.sendCode, filled: true, onTap: _sending ? null : _send),
          ]),
        ),
      ),
    ]);
  }
}

class CodeScreen extends StatefulWidget {
  const CodeScreen({super.key, required this.engine});
  final Engine engine;
  @override
  State<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<CodeScreen> {
  final _c = TextEditingController();
  final _focus = FocusNode();

  void _changed(String v) {
    setState(() {});
    if (v.length == widget.engine.codeLength) widget.engine.submitCode(v);
  }

  @override
  void didUpdateWidget(covariant CodeScreen old) {
    super.didUpdateWidget(old);
    if (widget.engine.authError != null && _c.text.length == widget.engine.codeLength) _c.clear();
  }

  @override
  Widget build(BuildContext context) {
    final t = T.of;
    final n = widget.engine.codeLength;
    final v = _c.text;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BackHeader(t.codeTitle, onBack: widget.engine.usePhone, size: 24),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(style: ts(14, c: C.text2, h: 1.5), children: [
              TextSpan(text: '${t.codeSub(widget.engine.phoneShown)} '),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: GestureDetector(
                  onTap: widget.engine.usePhone,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Text(t.changeNumber, style: ts(14, c: C.accent, w: FontWeight.w500)),
                  ),
                ),
              ),
            ])),
            const SizedBox(height: 24),
            Text(t.codeLabel, style: ts(12, w: FontWeight.w500, c: C.text2)),
            const SizedBox(height: 8),
            // Boxes are drawn from a single invisible text field.
            GestureDetector(
              onTap: () => _focus.requestFocus(),
              child: Stack(children: [
                Opacity(
                  opacity: 0,
                  child: SizedBox(
                    height: 56,
                    child: TextField(
                      controller: _c,
                      focusNode: _focus,
                      autofocus: true,
                      maxLength: n,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: _changed,
                    ),
                  ),
                ),
                Row(children: [
                  for (var i = 0; i < n; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Container(
                      width: 52,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: C.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: i == v.length ? C.accent : C.border,
                            width: i == v.length ? 2 : 1),
                      ),
                      child: Text(i < v.length ? v[i] : '', style: ts(22, w: FontWeight.w600)),
                    ),
                  ],
                ]),
              ]),
            ),
            ErrorLine(widget.engine.authError),
            const Spacer(),
            Center(
                child: Text(t.codeAuto,
                    textAlign: TextAlign.center, style: ts(13, c: C.text2, h: 1.5))),
          ]),
        ),
      ),
    ]);
  }
}

class PasswordScreen extends StatefulWidget {
  const PasswordScreen({super.key, required this.engine});
  final Engine engine;
  @override
  State<PasswordScreen> createState() => _PasswordScreenState();
}

class _PasswordScreenState extends State<PasswordScreen> {
  final _c = TextEditingController();
  bool _busy = false;

  Future<void> _go() async {
    if (_c.text.isEmpty) return;
    setState(() => _busy = true);
    await widget.engine.submitPassword(_c.text);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = T.of;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BackHeader(t.passwordTitle, onBack: widget.engine.usePhone, size: 24),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.passwordSub(widget.engine.passwordHint), style: ts(14, c: C.text2, h: 1.5)),
            const SizedBox(height: 24),
            AppField(controller: _c, label: t.passwordLabel, obscure: true, onSubmit: (_) => _go()),
            ErrorLine(widget.engine.authError),
            const Spacer(),
            WideButton(t.signIn, filled: true, onTap: _busy ? null : _go),
          ]),
        ),
      ),
    ]);
  }
}
