import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'playback_system_ui.dart';

/// The bottom annotation wins independently of each route's status bar style.
/// Keep layout insets: only the OS contrast scrim/divider becomes transparent.
class AndroidSystemBars extends StatefulWidget {
  const AndroidSystemBars({super.key, required this.child});
  final Widget child;

  @override
  State<AndroidSystemBars> createState() => _AndroidSystemBarsState();
}

class _AndroidSystemBarsState extends State<AndroidSystemBars> {
  final Set<Object> _activeOwners = <Object>{};
  final PortraitInsetsStabilizer _stabilizer = PortraitInsetsStabilizer();
  Orientation? _lastOrientation;
  late final void Function(Object owner, bool active) _ownerSetter =
      _setOwnerActive;

  void _setOwnerActive(Object owner, bool active) {
    if (active) {
      if (_activeOwners.add(owner) &&
          _lastOrientation == Orientation.landscape) {
        _stabilizer.markLandscape();
      }
    } else {
      _activeOwners.remove(owner);
    }
  }

  @override
  void dispose() {
    _stabilizer.dispose();
    _activeOwners.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final media = android ? MediaQuery.maybeOf(context) : null;
    _lastOrientation = media?.orientation;
    final stabilized = media == null
        ? null
        : _stabilizer.resolve(
            media,
            trackLandscape: _activeOwners.isNotEmpty,
            onTimeout: () {
              if (mounted) setState(() {});
            },
          );
    final scopedChild = PortraitInsetsScope(
      setOwnerActive: _ownerSetter,
      child: widget.child,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
        systemNavigationBarIconBrightness:
            Theme.of(context).brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      // 始终保持子树结构稳定，避免恢复期结束时重建 Navigator 或页面状态。
      child: media == null
          ? scopedChild
          : MediaQuery(data: stabilized ?? media, child: scopedChild),
    );
  }
}
