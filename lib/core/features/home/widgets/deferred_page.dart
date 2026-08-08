import 'package:flutter/material.dart';
import 'package:bis_alazhar/app/widgets/aurora_background.dart';

class DeferredPage extends StatefulWidget {
  const DeferredPage({
    super.key,
    required this.loadLibrary,
    required this.builder,
  });

  final Future<void> Function() loadLibrary;
  final Widget Function() builder;

  @override
  State<DeferredPage> createState() => _DeferredPageState();
}

class _DeferredPageState extends State<DeferredPage> {
  late Future<void> _loadFuture;

  @override
  void initState() {
    super.initState();
    _loadFuture = widget.loadLibrary();
  }

  @override
  void didUpdateWidget(covariant DeferredPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadLibrary != widget.loadLibrary) {
      _loadFuture = widget.loadLibrary();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loadFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.error == null) {
          return widget.builder();
        }

        return Stack(
          children: [
            const AuroraBackground(),
            _buildSkeleton(context),
          ],
        );
      },
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final base = colorScheme.onSurface.withAlpha(isDark ? 22 : 12);

    Widget box(double width, double height, {double radius = 16}) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: base,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
    }

    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 16,
      ),
      children: [
        Center(child: box(96, 96, radius: 48)),
        const SizedBox(height: 14),
        Center(child: box(160, 18, radius: 9)),
        const SizedBox(height: 22),
        box(double.infinity, 110),
        const SizedBox(height: 12),
        box(double.infinity, 74),
        const SizedBox(height: 12),
        box(double.infinity, 74),
        const SizedBox(height: 12),
        box(double.infinity, 74),
      ],
    );
  }
}
