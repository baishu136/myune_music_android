import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

/// 竖屏系统栏安全区稳定器：在横屏隐藏系统栏切回竖屏时，
/// 预先保留上一次已知的竖屏 viewPadding，避免系统栏尚未恢复时布局先按零边距排版再跳变。
class PortraitInsetsStabilizer {
  PortraitInsetsStabilizer({
    Duration recoveryTimeout = const Duration(milliseconds: 900),
  }) : _recoveryTimeout = recoveryTimeout;

  final Duration _recoveryTimeout;
  EdgeInsets? _portraitInsets;
  (double, double)? _portraitDisplay;
  bool _wasLandscape = false;
  bool _recoveringInsets = false;
  Timer? _insetRecovery;

  /// 根据当前 [MediaQueryData] 计算需要覆盖的竖屏安全区；无需介入时返回 null。
  MediaQueryData? resolve(
    MediaQueryData media, {
    required bool trackLandscape,
    required VoidCallback onTimeout,
  }) {
    if (media.orientation == Orientation.landscape) {
      if (trackLandscape) _wasLandscape = true;
      _recoveringInsets = false;
      _insetRecovery?.cancel();
      return null;
    }

    final display = (media.size.width, media.devicePixelRatio);
    if (_portraitDisplay != display) {
      _portraitDisplay = display;
      _portraitInsets = null;
      _recoveringInsets = false;
      _insetRecovery?.cancel();
    }

    if (_wasLandscape) {
      _wasLandscape = false;
      _recoveringInsets = true;
      _insetRecovery?.cancel();
      _insetRecovery = Timer(_recoveryTimeout, () {
        _recoveringInsets = false;
        onTimeout();
      });
    }

    final reported = media.viewPadding;
    final previous = _portraitInsets;
    if (previous == null) {
      _recoveringInsets = false;
      _insetRecovery?.cancel();
      _portraitInsets = reported;
      return null;
    }

    final restored =
        reported.left >= previous.left &&
        reported.top >= previous.top &&
        reported.right >= previous.right &&
        reported.bottom >= previous.bottom;
    if (_recoveringInsets && restored) {
      _recoveringInsets = false;
      _insetRecovery?.cancel();
    }

    if (!_recoveringInsets) {
      _portraitInsets = reported;
      return null;
    }

    // 恢复期间保持上一次已知的竖屏四边安全区，避免部分到达或超时前被零值覆盖。
    final stable = EdgeInsets.fromLTRB(
      math.max(previous.left, reported.left),
      math.max(previous.top, reported.top),
      math.max(previous.right, reported.right),
      math.max(previous.bottom, reported.bottom),
    );
    final padding = EdgeInsets.fromLTRB(
      math.max(0.0, stable.left - media.viewInsets.left),
      math.max(0.0, stable.top - media.viewInsets.top),
      math.max(0.0, stable.right - media.viewInsets.right),
      math.max(0.0, stable.bottom - media.viewInsets.bottom),
    );
    if (stable == media.viewPadding && padding == media.padding) {
      return null;
    }
    return media.copyWith(viewPadding: stable, padding: padding);
  }

  /// 当在横屏状态下首次接入播放页所有者时，标记当前已处于横屏周期。
  void markLandscape() {
    _wasLandscape = true;
    _recoveringInsets = false;
    _insetRecovery?.cancel();
  }

  /// 取消当前未完成的恢复状态（用于非激活态独立退出）。
  void cancelRecovery() {
    _wasLandscape = false;
    _recoveringInsets = false;
    _insetRecovery?.cancel();
  }

  void dispose() {
    _insetRecovery?.cancel();
    _insetRecovery = null;
  }
}

/// 根级系统栏安全区协调作用域，使弹层与退出返回主页同样免于横转竖边距跳变。
class PortraitInsetsScope extends InheritedWidget {
  const PortraitInsetsScope({
    super.key,
    required this.setOwnerActive,
    required super.child,
  });

  final void Function(Object owner, bool active) setOwnerActive;

  static PortraitInsetsScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PortraitInsetsScope>();

  @override
  bool updateShouldNotify(covariant PortraitInsetsScope oldWidget) =>
      oldWidget.setOwnerActive != setOwnerActive;
}

/// Native insets control also works when SDK36 enforces edge-to-edge.
class PlaybackSystemUi extends StatefulWidget {
  const PlaybackSystemUi({super.key, this.active = true, required this.child});
  final bool active;
  final Widget child;
  @override
  State<PlaybackSystemUi> createState() => _PlaybackSystemUiState();
}

class _PlaybackSystemUiState extends State<PlaybackSystemUi>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('com.myune.music/playback_ui');
  static int _owners = 0;
  bool _owns = false;
  final PortraitInsetsStabilizer _stabilizer = PortraitInsetsStabilizer();
  PortraitInsetsScope? _scope;
  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  void _update(bool enabled) {
    if (!_android) return;
    if (_owns != enabled) {
      _owners += enabled ? 1 : -1;
      _owns = enabled;
    }
    _scope?.setOwnerActive(this, enabled);
    unawaited(_channel.invokeMethod<void>('setPlaybackActive', _owners > 0));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _update(widget.active);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextScope = PortraitInsetsScope.maybeOf(context);
    if (!identical(_scope, nextScope)) {
      _scope?.setOwnerActive(this, false);
      _scope = nextScope;
      if (_android) {
        _scope?.setOwnerActive(this, widget.active);
      }
    }
  }

  @override
  void didUpdateWidget(covariant PlaybackSystemUi oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _update(widget.active);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _update(widget.active);
  }

  @override
  void dispose() {
    _stabilizer.dispose();
    _scope?.setOwnerActive(this, false);
    _scope = null;
    WidgetsBinding.instance.removeObserver(this);
    _update(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_scope != null) {
      return widget.child;
    }
    final media = MediaQuery.maybeOf(context);
    if (!_android || media == null) {
      _stabilizer.cancelRecovery();
      return widget.child;
    }
    MediaQueryData? stabilized;
    if (!widget.active) {
      _stabilizer.cancelRecovery();
    } else {
      stabilized = _stabilizer.resolve(
        media,
        trackLandscape: true,
        onTimeout: () {
          if (mounted) setState(() {});
        },
      );
    }
    // 始终保留同一层 MediaQuery，防止横竖屏切换增删包装节点而重建整棵播放页子树。
    return MediaQuery(data: stabilized ?? media, child: widget.child);
  }
}
