import 'package:flutter/material.dart';

String logoAsset(bool dark) =>
    dark ? 'assets/images/logodark.png' : 'assets/images/logo.png';

Color logoGold(bool dark) =>
    dark ? const Color(0xffecc476) : const Color(0xff946615);

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      logoAsset(Theme.of(context).brightness == Brightness.dark),
      width: width,
      height: width * 0.63,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
  }
}
