import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_text_field.dart';
import '../../../widgets/atoms/mise_text_link.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../../../widgets/molecules/success_banner.dart';
import '../auth_error_messages.dart';
import '../auth_validators.dart';
import '../data/auth_repository.dart';

/// 6-digit code entry shared by email verification (AUTH-03) and password
/// reset (AUTH-06): code field, Verify button, and "Resend code" with a
/// countdown that follows the server's `resendAfterSeconds`.
class OtpForm extends StatefulWidget {
  const OtpForm({
    super.key,
    required this.verifyLabel,
    required this.onVerify,
    required this.onResend,
    this.initialCooldown = Duration.zero,
    this.resendOnOpen = false,
    this.onError,
  });

  final String verifyLabel;

  /// Sends the code. Throws [ApiException] when it is rejected.
  final Future<void> Function(String code) onVerify;

  /// Asks for a new code and returns the new cooldown.
  final Future<OtpTiming> Function() onResend;

  /// Time before "Resend code" is allowed, e.g. 60 s after registering.
  final Duration initialCooldown;

  /// Request a fresh code as soon as the screen opens (coming from Login
  /// with an unverified account, where the old code may have expired).
  final bool resendOnOpen;

  /// Lets the screen react to some codes itself (e.g. already verified).
  /// Return true when handled, so no message is shown.
  final bool Function(ApiException e)? onError;

  @override
  State<OtpForm> createState() => _OtpFormState();
}

class _OtpFormState extends State<OtpForm> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  Timer? _timer;
  int _secondsLeft = 0;
  bool _verifying = false;
  bool _resending = false;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _startCooldown(widget.initialCooldown);
    if (widget.resendOnOpen) {
      // After the first frame, so the screen is visible while it loads.
      WidgetsBinding.instance.addPostFrameCallback((_) => _resend());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown(Duration duration) {
    _timer?.cancel();
    setState(() => _secondsLeft = duration.inSeconds);
    if (_secondsLeft <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) timer.cancel();
    });
  }

  void _showError(ApiException e) {
    if (widget.onError?.call(e) ?? false) return;
    setState(() => _error = authErrorMessage(e));
  }

  Future<void> _verify() async {
    setState(() {
      _error = null;
      _info = null;
    });
    if (!_formKey.currentState!.validate()) return;
    setState(() => _verifying = true);
    try {
      await widget.onVerify(_code.text);
    } on ApiException catch (e) {
      if (mounted) _showError(e);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _error = null;
      _info = null;
      _resending = true;
    });
    try {
      final timing = await widget.onResend();
      if (!mounted) return;
      _code.clear();
      // Generic on purpose: the server does not confirm the email exists.
      setState(
        () => _info = 'If the address is registered, a new code is on its way.',
      );
      _startCooldown(timing.resendAfter);
    } on ApiException catch (e) {
      if (mounted) _showError(e);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  String get _countdown {
    final m = _secondsLeft ~/ 60;
    final s = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final canResend = _secondsLeft <= 0 && !_resending && !_verifying;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!),
            const SizedBox(height: MiseSpacing.lg),
          ],
          if (_info != null) ...[
            SuccessBanner(message: _info!),
            const SizedBox(height: MiseSpacing.md),
          ],
          MiseTextField(
            label: 'Verification code',
            controller: _code,
            hint: '6-digit code',
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
            // Digits only, max 6. Kept as text so "048291" keeps its zero.
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            validator: AuthValidators.otp,
            onSubmitted: (_) => _verify(),
          ),
          const SizedBox(height: MiseSpacing.xl),
          MiseButton(
            label: widget.verifyLabel,
            loading: _verifying,
            onPressed: _verify,
          ),
          const SizedBox(height: MiseSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text("Didn't get it?", style: MiseText.bodySmall),
              MiseTextLink(
                label: _secondsLeft > 0
                    ? 'Resend code in $_countdown'
                    : 'Resend code',
                onTap: canResend ? _resend : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
