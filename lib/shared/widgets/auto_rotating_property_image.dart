import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'shimmer_placeholder.dart';

class AutoRotatingPropertyImage extends StatefulWidget {
  const AutoRotatingPropertyImage({
    required this.images,
    required this.fit,
    this.rotationInterval = const Duration(seconds: 4),
    this.showProgress = true,
    super.key,
  });

  final List<String> images;
  final BoxFit fit;
  final Duration rotationInterval;
  final bool showProgress;

  @override
  State<AutoRotatingPropertyImage> createState() =>
      _AutoRotatingPropertyImageState();
}

class _AutoRotatingPropertyImageState extends State<AutoRotatingPropertyImage>
    with WidgetsBindingObserver {
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant AutoRotatingPropertyImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.images != widget.images) {
      _index = 0;
      _startTimer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (widget.images.length < 2) return;
    _timer = Timer.periodic(widget.rotationInterval, (_) {
      if (mounted) setState(() => _index = (_index + 1) % widget.images.length);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) {
      return const ColoredBox(
        color: Color(0xFFE4E9E1),
        child: Center(child: Icon(Icons.home_work_outlined, size: 48)),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          child: CachedNetworkImage(
            key: ValueKey<String>(widget.images[_index]),
            imageUrl: widget.images[_index],
            fit: widget.fit,
            placeholder: (BuildContext context, String url) =>
                const ShimmerPlaceholder(),
            errorWidget: (BuildContext context, String url, Object error) =>
                const ColoredBox(
              color: Color(0xFFE4E9E1),
              child: Center(
                child: Icon(Icons.home_work_outlined,
                    size: 48, color: Color(0xFF747A72)),
              ),
            ),
          ),
        ),
        if (widget.showProgress && widget.images.length > 1)
          Positioned(
            top: 11,
            left: 12,
            right: 12,
            child: Row(
              children: List<Widget>.generate(widget.images.length, (int index) {
                return Expanded(
                  child: Container(
                    height: 3,
                    margin: EdgeInsets.only(
                      right: index == widget.images.length - 1 ? 0 : 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(
                        alpha: index == _index ? 1 : .48,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}
