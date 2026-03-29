import 'package:flutter/material.dart';

class ConfettiOverlay extends StatelessWidget {
  final bool isVisible;
  final Widget child;

  const ConfettiOverlay({
    super.key,
    required this.isVisible,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isVisible)
          const Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Text('🎉', style: TextStyle(fontSize: 80)),
              ),
            ),
          ),
      ],
    );
  }
}
