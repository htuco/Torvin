import 'package:material_ui/material_ui.dart';
import 'package:torvin_core/torvin_core.dart';

/// Sekcija se jednom pojavi i priđe odozdo kad se prvi put nacrta. Ostaje živa i kad je lista skrola daleko, da se
/// pri povratku ne animira ponovo. Uz isključene animacije je odmah na mjestu.
class Appear extends StatefulWidget {
  const Appear({super.key, required this.child});

  final Widget child;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppConstants.appearDuration,
      curve: Curves.easeOutCubic,
      child: widget.child,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(offset: Offset(0, AppConstants.appearOffset * (1 - value)), child: child),
      ),
    );
  }
}
