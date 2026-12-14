import 'package:flutter/material.dart';

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      Theme.of(context).brightness == Brightness.dark
          ? 'assets/images/logodark.png'
          : 'assets/images/logo.png',
      width: width,
      height: width * 0.63,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
  }
}
