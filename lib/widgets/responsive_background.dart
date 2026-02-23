// ignore_for_file: deprecated_member_use, unused_import

import 'package:flutter/material.dart';

class ResponsiveBackground extends StatelessWidget {
  final Widget child;
  final String imagePath;
  final double opacity;

  const ResponsiveBackground({
    super.key,
    required this.child,
    required this.imagePath,
    this.opacity = 0.7,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              // Responsive Background
              _buildBackground(context),
              // Content
              SafeArea(child: child),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBackground(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Stack(
      children: [
        // Main background image with error handling
        Container(
          width: size.width,
          height: size.height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.deepPurple.shade900,
                Colors.black87,
                Colors.black,
              ],
            ),
          ),
          child: Image.asset(
            imagePath,
            width: size.width,
            height: size.height,
            fit: _getFit(size),
            alignment: Alignment.center,
            errorBuilder: (context, error, stackTrace) {
              // Fallback gradient if image fails to load
              return const SizedBox.shrink();
            },
          ),
        ),
        // Gradient overlay for better readability
        Container(
          width: size.width,
          height: size.height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withOpacity(0.8),
                Colors.black.withOpacity(0.6),
                Colors.black.withOpacity(0.4),
              ],
            ),
          ),
        ),
      ],
    );
  }

  BoxFit _getFit(Size size) {
    // Use cover for most cases, contain for very wide or very tall screens
    return BoxFit.cover;
  }
}
