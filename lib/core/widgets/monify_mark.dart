import 'package:flutter/widgets.dart';

import '../monify_brand.dart';

class MonifyMark extends StatelessWidget {
  const MonifyMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      MonifyBrand.iconAsset,
      width: size,
      height: size,
      cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
      excludeFromSemantics: true,
    );
  }
}
