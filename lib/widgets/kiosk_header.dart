import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../utils/formatters.dart';

class KioskClock extends StatefulWidget {
  const KioskClock({this.compact = false, super.key});

  final bool compact;

  @override
  State<KioskClock> createState() => _KioskClockState();
}

class _KioskClockState extends State<KioskClock> {
  DateTime _now = DateTime.now();
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    String two(int number) => number.toString().padLeft(2, '0');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${two(_now.hour)}:${two(_now.minute)}:${two(_now.second)}',
          key: const Key('kiosk-time'),
          style: theme.titleSmall,
        ),
        if (!widget.compact) Text(formatDate(_now), style: theme.labelSmall),
      ],
    );
  }
}

class HeaderMessage extends StatefulWidget {
  const HeaderMessage(this.message, {super.key});
  final String message;

  @override
  State<HeaderMessage> createState() => _HeaderMessageState();
}

class _HeaderMessageState extends State<HeaderMessage> {
  final _scroll = ScrollController();
  Timer? _restart;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  Future<void> _play() async {
    if (!mounted || !_scroll.hasClients) return;
    final distance = _scroll.position.maxScrollExtent;
    if (distance <= 0) return;
    _scroll.jumpTo(0);
    await _scroll.animateTo(
      distance,
      duration: Duration(milliseconds: (distance * 16).ceil()),
      curve: Curves.linear,
    );
    if (mounted) _restart = Timer(const Duration(seconds: 1), _play);
  }

  @override
  void dispose() {
    _restart?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = Text(
      widget.message,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleSmall?.copyWith(
        color: theme.colorScheme.primary,
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return text;
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(horizontal: constraints.maxWidth),
            child: text,
          );
        },
      ),
    );
  }
}
