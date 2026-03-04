import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

class Spinner extends StatelessWidget {
  final double size;
  final Color? color;
  const Spinner({super.key, this.size = 120, this.color});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ColorFiltered(
        colorFilter: ColorFilter.mode(
          color ?? Theme.of(context).colorScheme.primary,
          BlendMode.srcIn,
        ),
        child: Lottie.asset(
          'assets/lottie/Loading.json',
          width: size,
          height: size,
          fit: BoxFit.contain,
          repeat: true,
        ),
      ),
    );
  }
}
