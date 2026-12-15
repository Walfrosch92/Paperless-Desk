import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/state/server.dart';

/// Eigenes Logo der Paperless-Weboberfläche (PNG, JPG, GIF oder SVG).
/// Zeigt nichts, solange keins gesetzt ist oder es ausgeblendet wurde.
class ServerLogo extends ConsumerWidget {
  final double height;
  final double? maxWidth;
  final EdgeInsetsGeometry padding;
  const ServerLogo({super.key, this.height = 36, this.maxWidth, this.padding = EdgeInsets.zero});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logo = ref.watch(serverLogoProvider).value;
    if (logo == null) return const SizedBox.shrink();
    final (bytes, svg) = logo;
    final image = svg
        ? SvgPicture.memory(bytes, height: height, fit: BoxFit.contain, alignment: Alignment.centerLeft)
        : Image.memory(bytes,
            height: height,
            fit: BoxFit.contain,
            alignment: Alignment.centerLeft,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => const SizedBox.shrink());
    return Padding(
      padding: padding,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity, maxHeight: height),
        // widthFactor: nur so breit wie das Logo selbst – kein Leerraum daneben.
        child: Align(alignment: Alignment.centerLeft, widthFactor: 1, heightFactor: 1, child: image),
      ),
    );
  }
}
