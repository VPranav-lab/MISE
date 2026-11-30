import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_icons.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_text_field.dart';

/// Full-screen camera that reads a product barcode (FR5) and pops with it.
///
/// The phone vibrates when a code is recognised (FR7). If the camera is
/// refused or unavailable, the page explains it and offers to type the
/// code; the user can always go back and fill the form by hand.
class BarcodeScannerPage extends StatefulWidget {
  const BarcodeScannerPage({super.key});

  @override
  State<BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<BarcodeScannerPage> {
  final _controller = MobileScannerController(
    // Retail product codes only: avoids reading unrelated QR codes.
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
  );
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return; // The camera keeps reporting the same code.
    final code = capture.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .firstOrNull;
    if (code == null) return;
    _done = true;
    HapticFeedback.heavyImpact();
    Navigator.of(context).pop(code);
  }

  Future<void> _typeCode() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _TypeCodeDialog(),
    );
    if (code != null && mounted) Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => _CameraError(
              permissionDenied:
                  error.errorCode == MobileScannerErrorCode.permissionDenied,
              onTypeCode: _typeCode,
            ),
          ),
          const _Viewfinder(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(MiseSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton.filled(
                      tooltip: 'Close scanner',
                      style: IconButton.styleFrom(
                        backgroundColor: MiseColors.surface,
                        foregroundColor: MiseColors.textPrimary,
                      ),
                      icon: const Icon(MiseIcons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Point the camera at the product barcode',
                    textAlign: TextAlign.center,
                    style: MiseText.body.copyWith(color: MiseColors.onPrimary),
                  ),
                  const SizedBox(height: MiseSpacing.lg),
                  MiseButton(
                    label: 'Type the code instead',
                    variant: MiseButtonVariant.secondary,
                    onPressed: _typeCode,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Frame showing where to place the barcode.
class _Viewfinder extends StatelessWidget {
  const _Viewfinder();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Container(
          width: 280,
          height: 160,
          decoration: BoxDecoration(
            border: Border.all(color: MiseColors.onPrimary, width: 3),
            borderRadius: MiseRadius.lgAll,
          ),
        ),
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({
    required this.permissionDenied,
    required this.onTypeCode,
  });

  final bool permissionDenied;
  final VoidCallback onTypeCode;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: MiseColors.background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(MiseSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined, size: 48),
              const SizedBox(height: MiseSpacing.lg),
              Text(
                permissionDenied
                    ? 'MISE needs the camera to scan barcodes. You can allow '
                          'it in the phone settings, or type the code.'
                    : 'The camera is not available. You can type the code '
                          'or fill in the details by hand.',
                textAlign: TextAlign.center,
                style: MiseText.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypeCodeDialog extends StatefulWidget {
  const _TypeCodeDialog();

  @override
  State<_TypeCodeDialog> createState() => _TypeCodeDialogState();
}

class _TypeCodeDialogState extends State<_TypeCodeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.of(context).pop(_code.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Type the barcode'),
      content: Form(
        key: _formKey,
        child: MiseTextField(
          label: 'Barcode number',
          controller: _code,
          hint: 'e.g. 3428270003131',
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          validator: (v) => (v ?? '').trim().length < 8
              ? 'Enter the 8 to 13 digits under the barcode'
              : null,
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _submit, child: const Text('Look up')),
      ],
    );
  }
}
