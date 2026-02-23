import 'package:flutter/material.dart';

class BackgroundImage extends StatelessWidget {
  final String imagePath;
  final double? opacity;
  final BoxFit fit;

  const BackgroundImage({
    super.key,
    required this.imagePath,
    this.opacity = 0.6,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Stack(
        children: [
          // Background Image
          Image.asset(
            imagePath,
            fit: fit,
            width: double.infinity,
            height: double.infinity,
          ),
          // Dark Overlay
          Container(color: Colors.black.withOpacity(opacity!)),
        ],
      ),
    );
  }
}
