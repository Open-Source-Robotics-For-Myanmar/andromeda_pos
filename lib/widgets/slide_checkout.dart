import 'package:material_ui/material_ui.dart';

class SlideCheckout extends StatefulWidget {
  const SlideCheckout({
    required this.enabled,
    required this.onConfirm,
    super.key,
  });
  final bool enabled;
  final Future<void> Function() onConfirm;
  @override
  State<SlideCheckout> createState() => _SlideCheckoutState();
}

class _SlideCheckoutState extends State<SlideCheckout> {
  double _distance = 0;
  bool _submitting = false;
  bool get _enabled => widget.enabled && !_submitting;
  @override
  void didUpdateWidget(covariant SlideCheckout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _distance = 0;
  }

  Future<void> _finish(double travel) async {
    if (!_enabled) return;
    if (travel <= 0 || _distance < travel * .9) {
      setState(() => _distance = 0);
      return;
    }
    setState(() => _submitting = true);
    try {
      await widget.onConfirm();
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
          _distance = 0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        const thumb = 56.0;
        final travel = (constraints.maxWidth - thumb - 8).clamp(
          0.0,
          double.infinity,
        );
        return Semantics(
          label: 'Slide right to checkout and view invoice',
          enabled: _enabled,
          child: GestureDetector(
            key: const Key('checkout-slide-track'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: _enabled
                ? (_) => setState(() => _distance = 0)
                : null,
            onHorizontalDragUpdate: _enabled
                ? (d) => setState(
                    () =>
                        _distance = (_distance + d.delta.dx).clamp(0.0, travel),
                  )
                : null,
            onHorizontalDragEnd: _enabled ? (_) => _finish(travel) : null,
            onHorizontalDragCancel: () => setState(() => _distance = 0),
            child: Container(
              height: 58,
              decoration: BoxDecoration(
                color: _enabled
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 64, right: 8),
                      child: Center(
                        child: Text(
                          _submitting ? 'Processing…' : 'Slide to invoice',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: TextStyle(
                            color: _enabled
                                ? scheme.onPrimaryContainer
                                : scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 4 + _distance,
                    top: 4,
                    bottom: 4,
                    width: thumb,
                    child: Container(
                      key: const Key('checkout-slide-handle'),
                      decoration: BoxDecoration(
                        color: _enabled ? scheme.primary : scheme.outline,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.keyboard_double_arrow_right_rounded,
                        color: scheme.onPrimary,
                        size: 30,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
