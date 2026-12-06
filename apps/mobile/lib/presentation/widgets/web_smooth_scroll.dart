import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Controller scroll web dengan fisika **Antigravity Inertial Lerp** berbasis [Ticker].
///
/// Mengakumulasi delta roda mouse (`PointerScrollEvent`) ke [_targetOffset] dan
/// menggerakkan posisi aktual menggunakan friksi mulus (`lerp 0.14`) per frame,
/// sambil tetap sinkron instan terhadap drag scrollbar, trackpad halus,
/// maupun navigasi terprogram (`Scrollable.ensureVisible`).
class WebSmoothScrollController extends ScrollController {
  WebSmoothScrollController({
    super.initialScrollOffset,
    super.keepScrollOffset,
    super.debugLabel,
  }) {
    addListener(_handleOffsetChanged);
  }

  /// Faktor friksi lerp per frame (`0.14`).
  static const double lerpFactor = 0.14;

  /// Ambang batas penghentian ticker dalam satuan piksel (`0.5px`).
  static const double stopThreshold = 0.5;

  /// Ambang delta minimal roda mouse; di bawah nilai ini dianggap trackpad halus.
  static const double trackpadDeltaThreshold = 18.0;

  bool enabled = false;

  bool _isDisposed = false;
  double _targetOffset = 0.0;
  bool _isJumpingFromTicker = false;
  Ticker? _ticker;

  final ValueNotifier<double> _offsetNotifier = ValueNotifier<double>(0.0);

  /// Menandakan apakah controller sudah di-dispose agar widget anak tidak mengaksesnya saat unmount.
  bool get isDisposed => _isDisposed;

  /// Stream ringan posisi scroll aktual untuk efek parallax/spatial tanpa `setState` penuh.
  ValueListenable<double> get offsetListenable => _offsetNotifier;

  /// Nilai target offset saat ini (berguna untuk inspeksi state).
  double get targetOffset => _targetOffset;

  void _attachTicker(Ticker ticker) {
    if (_isDisposed) return;
    if (_ticker != null && _ticker != ticker && _ticker!.isActive) {
      _ticker!.stop();
    }
    _ticker = ticker;
    if (hasClients && positions.length == 1) {
      _targetOffset = offset;
      _offsetNotifier.value = offset;
    }
  }

  void _detachTicker(Ticker? ticker) {
    if (ticker != null && ticker.isActive) {
      ticker.stop();
    }
    if (_ticker == ticker) {
      _ticker = null;
    }
  }

  void _handleOffsetChanged() {
    if (_isDisposed || !hasClients || positions.length != 1) return;
    final current = offset;
    _offsetNotifier.value = current;

    // Jika perubahan offset berasal dari luar ticker (drag scrollbar, sentuhan,
    // trackpad, atau Scrollable.ensureVisible), sinkronkan _targetOffset instan.
    if (!_isJumpingFromTicker) {
      _stopTickerIfActive();
      _targetOffset = current;
    }
  }

  /// Menghentikan inersia aktif dan menyelaraskan [_targetOffset] ke `controller.offset`.
  void syncToCurrentOffset() {
    if (_isDisposed) return;
    _stopTickerIfActive();
    if (hasClients && positions.length == 1) {
      _targetOffset = offset;
    }
  }

  void _stopTickerIfActive() {
    final ticker = _ticker;
    if (ticker != null && ticker.isActive) {
      ticker.stop();
    }
  }

  void _accumulateWheelDelta(double deltaY) {
    if (_isDisposed || !hasClients || positions.length != 1) return;
    final pos = position;
    final minExtent = pos.minScrollExtent < 0.0 ? pos.minScrollExtent : 0.0;
    final maxExtent = pos.maxScrollExtent;

    final ticker = _ticker;
    if (ticker == null) {
      // Fallback aman bila ticker belum terpasang
      final next = (offset + deltaY).clamp(minExtent, maxExtent).toDouble();
      _targetOffset = next;
      jumpTo(next);
      return;
    }

    if (!ticker.isActive) {
      _targetOffset = offset;
    }

    _targetOffset =
        (_targetOffset + deltaY).clamp(minExtent, maxExtent).toDouble();

    if ((_targetOffset - offset).abs() >= stopThreshold && !ticker.isActive) {
      ticker.start();
    }
  }

  void _onTick(Duration _) {
    if (_isDisposed || !enabled || !hasClients || positions.length != 1) {
      _stopTickerIfActive();
      return;
    }

    final pos = position;
    final minExtent = pos.minScrollExtent < 0.0 ? pos.minScrollExtent : 0.0;
    final maxExtent = pos.maxScrollExtent;
    _targetOffset = _targetOffset.clamp(minExtent, maxExtent).toDouble();

    double currentOffset = offset;
    final diff = _targetOffset - currentOffset;

    if (diff.abs() < stopThreshold) {
      _jumpFromTicker(_targetOffset);
      _stopTickerIfActive();
      return;
    }

    currentOffset += (_targetOffset - currentOffset) * lerpFactor;
    final clampedNext = currentOffset.clamp(minExtent, maxExtent).toDouble();
    _jumpFromTicker(clampedNext);

    if (_isDisposed || !hasClients || positions.length != 1) {
      _stopTickerIfActive();
      return;
    }

    if ((_targetOffset - offset).abs() < stopThreshold) {
      _jumpFromTicker(_targetOffset);
      _stopTickerIfActive();
    }
  }

  void _jumpFromTicker(double value) {
    if (_isDisposed || !hasClients || positions.length != 1) return;
    if ((offset - value).abs() < 0.01) return;
    _isJumpingFromTicker = true;
    try {
      jumpTo(value);
    } finally {
      _isJumpingFromTicker = false;
    }
  }

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _WebSmoothScrollPosition(
      controller: this,
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
    );
  }

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _stopTickerIfActive();
    _ticker = null;
    removeListener(_handleOffsetChanged);
    _offsetNotifier.dispose();
    super.dispose();
  }
}

class _WebSmoothScrollPosition extends ScrollPositionWithSingleContext {
  final WebSmoothScrollController controller;

  _WebSmoothScrollPosition({
    required this.controller,
    required super.physics,
    required super.context,
    required super.initialPixels,
    required super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  @override
  void pointerScroll(double delta) {
    if (delta == 0.0) return;

    // Nonaktif pada mobile/narrow viewport, reduced-motion, atau sentuhan trackpad halus (< 18px)
    if (controller.isDisposed ||
        !controller.enabled ||
        delta.abs() < WebSmoothScrollController.trackpadDeltaThreshold) {
      controller.syncToCurrentOffset();
      super.pointerScroll(delta);
      controller.syncToCurrentOffset();
      return;
    }

    controller._accumulateWheelDelta(delta);
  }
}

/// Wrapper scroll khusus Flutter Web desktop (`kIsWeb`) yang mengelola siklus hidup
/// [Ticker] untuk [WebSmoothScrollController] serta menyinkronkan interaksi pointer/scrollbar.
class WebSmoothScroll extends StatefulWidget {
  final WebSmoothScrollController controller;
  final Widget child;

  const WebSmoothScroll({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  State<WebSmoothScroll> createState() => _WebSmoothScrollState();
}

class _WebSmoothScrollState extends State<WebSmoothScroll>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      if (!mounted ||
          widget.controller.isDisposed ||
          !widget.controller.hasClients) {
        _ticker?.stop();
        return;
      }
      widget.controller._onTick(elapsed);
    });
    if (!widget.controller.isDisposed) {
      widget.controller._attachTicker(_ticker!);
    }
  }

  @override
  void didUpdateWidget(covariant WebSmoothScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (!oldWidget.controller.isDisposed) {
        oldWidget.controller._detachTicker(_ticker);
      }
      if (_ticker != null && !widget.controller.isDisposed) {
        widget.controller._attachTicker(_ticker!);
      }
    }
  }

  @override
  void deactivate() {
    _ticker?.stop();
    super.deactivate();
  }

  @override
  void dispose() {
    _ticker?.stop();
    if (!widget.controller.isDisposed) {
      widget.controller._detachTicker(_ticker);
    }
    _ticker?.dispose();
    _ticker = null;
    super.dispose();
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (!mounted || widget.controller.isDisposed) return;
    if (event is PointerScrollEvent) {
      if (!widget.controller.enabled ||
          event.scrollDelta.dy.abs() <
              WebSmoothScrollController.trackpadDeltaThreshold) {
        widget.controller.syncToCurrentOffset();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = kIsWeb &&
        MediaQuery.sizeOf(context).width >= 1024 &&
        !MediaQuery.of(context).disableAnimations;

    if (!widget.controller.isDisposed) {
      if (!isEnabled && widget.controller.enabled) {
        widget.controller.syncToCurrentOffset();
      }
      widget.controller.enabled = isEnabled;
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (!widget.controller.isDisposed) {
          widget.controller.syncToCurrentOffset();
        }
      },
      onPointerPanZoomStart: (_) {
        if (!widget.controller.isDisposed) {
          widget.controller.syncToCurrentOffset();
        }
      },
      onPointerSignal: _handlePointerSignal,
      child: widget.child,
    );
  }
}
