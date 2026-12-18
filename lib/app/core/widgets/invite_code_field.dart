import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../data/models/referral.dart';
import '../theme/app_colors.dart';

/// What to tell the player when a code is refused.
String codeProblemText(CodeProblem problem) => switch (problem) {
  CodeProblem.invalid => 'refer.err_invalid'.tr,
  CodeProblem.own => 'refer.err_own'.tr,
  CodeProblem.alreadyUsed => 'refer.err_used'.tr,
  CodeProblem.tooLate => 'refer.err_late'.trParams({
    'days': '${Referrals.codeWindow.inDays}',
  }),
};

/// A box for an invite code or link, with Paste and Apply.
///
/// Paste matters most in the Android app: someone who downloads the APK from
/// the website has the invite link copied, and pastes it here.
class InviteCodeField extends StatefulWidget {
  const InviteCodeField({super.key, required this.onApply});

  /// Returns an error to show, or null when the code was taken.
  final Future<String?> Function(String text) onApply;

  @override
  State<InviteCodeField> createState() => _InviteCodeFieldState();
}

class _InviteCodeFieldState extends State<InviteCodeField> {
  final _text = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    // A pasted invite link becomes just its code.
    setState(() {
      _text.text = Referrals.parse(text) ?? text.trim();
      _error = null;
    });
  }

  Future<void> _apply() async {
    if (_busy) return;
    setState(() => _busy = true);
    final error = await widget.onApply(_text.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _text,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            onSubmitted: (_) => _apply(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
            ),
            decoration: InputDecoration(
              hintText: 'refer.code_hint'.tr,
              hintStyle: const TextStyle(
                fontWeight: FontWeight.w400,
                letterSpacing: 0,
              ),
              errorText: _error,
              errorMaxLines: 2,
              isDense: true,
              prefixIcon: const Icon(Icons.card_giftcard_rounded),
              suffixIcon: TextButton(
                onPressed: _paste,
                child: Text('refer.paste'.tr),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: _busy ? null : _apply,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text('refer.apply'.tr),
          ),
        ),
      ],
    );
  }
}
