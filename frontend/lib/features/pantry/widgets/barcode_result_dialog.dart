import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/image_placeholder.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/molecules/mise_dialog.dart';
import '../data/product_lookup.dart';

enum BarcodeResultAction { useProduct, scanAgain, enterManually }

/// "Product found!" overlay (D2): product summary, Use this product,
/// Scan again, close. Returns null when closed.
Future<BarcodeResultAction?> showProductFoundDialog(
  BuildContext context,
  ProductInfo product,
) {
  return showDialog<BarcodeResultAction>(
    context: context,
    builder: (context) => MiseDialog(
      title: 'Product found!',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ImagePlaceholder(size: 80),
              const SizedBox(width: MiseSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.name, style: MiseText.h3),
                    if (product.packageSize != null)
                      Text(product.packageSize!, style: MiseText.caption),
                    Text(
                      'Barcode recognised',
                      style: MiseText.caption.copyWith(
                        color: MiseColors.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: MiseSpacing.lg),
          const Text(
            'Product details can be filled automatically. Please check the '
            'quantity and enter the expiry date printed on the package.',
            style: MiseText.caption,
          ),
          const SizedBox(height: MiseSpacing.xl),
          MiseButton(
            label: 'Use this product',
            onPressed: () =>
                Navigator.of(context).pop(BarcodeResultAction.useProduct),
          ),
          const SizedBox(height: MiseSpacing.md),
          MiseButton(
            label: 'Scan again',
            variant: MiseButtonVariant.secondary,
            onPressed: () =>
                Navigator.of(context).pop(BarcodeResultAction.scanAgain),
          ),
        ],
      ),
    ),
  );
}

/// Unknown barcode: the user scans again or fills the form by hand.
Future<BarcodeResultAction?> showProductNotFoundDialog(BuildContext context) {
  return showDialog<BarcodeResultAction>(
    context: context,
    builder: (context) => MiseDialog(
      title: 'Product not found',
      actions: [
        MiseButton(
          label: 'Scan again',
          variant: MiseButtonVariant.secondary,
          onPressed: () =>
              Navigator.of(context).pop(BarcodeResultAction.scanAgain),
        ),
        MiseButton(
          label: 'Enter by hand',
          onPressed: () =>
              Navigator.of(context).pop(BarcodeResultAction.enterManually),
        ),
      ],
      child: const Text(
        "We don't know this barcode yet. You can enter the details yourself.",
        style: MiseText.bodySmall,
      ),
    ),
  );
}
