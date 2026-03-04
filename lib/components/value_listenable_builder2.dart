import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Helper para escuchar dos ValueNotifier a la vez en un solo widget.
/// Útil para filtros combinados en listas o formularios.
class ValueListenableBuilder2<A, B> extends StatelessWidget {
  final ValueListenable<A> first;
  final ValueListenable<B> second;
  final Widget Function(BuildContext, A, B, Widget?) builder;
  final Widget? child;
  const ValueListenableBuilder2({
    required this.first,
    required this.second,
    required this.builder,
    this.child,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<A>(
      valueListenable: first,
      builder: (context, a, _) => ValueListenableBuilder<B>(
        valueListenable: second,
        builder: (context, b, __) => builder(context, a, b, child),
      ),
    );
  }
}
