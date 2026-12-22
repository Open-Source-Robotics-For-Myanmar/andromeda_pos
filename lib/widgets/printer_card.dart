import 'package:material_ui/material_ui.dart';

import '../data/printer_service.dart';
import '../utils/layout.dart';
import 'common_widgets.dart';

class PrinterCard extends StatefulWidget {
  const PrinterCard({this.service, super.key});
  final PrinterService? service;
  @override
  State<PrinterCard> createState() => _PrinterCardState();
}

class _PrinterCardState extends State<PrinterCard> {
  final _form = GlobalKey<FormState>();
  final _url = TextEditingController();
  int _paper = 80;
  bool _busy = false;
  bool _loading = true;
  String? _message;
  bool _failed = false;
  PrinterService get _service => widget.service ?? receiptPrinter;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final config = await _service.load();
      if (!mounted) return;
      setState(() {
        _url.text = config.url;
        _paper = config.paperMm;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = 'Cannot load printer settings. $error';
          _failed = true;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _run({required bool test}) async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final config = PrinterConfig(url: _url.text, paperMm: _paper);
      if (test) {
        final job = await _service.printTest(config);
        if (mounted) {
          setState(
            () => _message = job == null
                ? 'Test submitted to CUPS.'
                : 'Test submitted to CUPS · Job $job',
          );
        }
      } else {
        await _service.save(config);
        if (mounted) setState(() => _message = 'Printer settings saved.');
      }
      _failed = false;
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = error.toString();
          _failed = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = useCompactLayout(context);
    return Card(
      elevation: 0,
      child: Padding(
        padding: adaptiveCardPadding(context),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Printer settings',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              SizedBox(height: compact ? 4 : 8),
              const Text(
                'Enter the printer queue URL from your Linux CUPS server. Save to use it for sale vouchers. Print Test uses the values shown here.',
              ),
              SizedBox(height: compact ? 8 : 12),
              TextFormField(
                key: const Key('printer-url'),
                controller: _url,
                enabled: !_busy && !_loading,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'CUPS printer URL',
                  hintText: defaultPrinterUrl,
                ),
                validator: (value) {
                  try {
                    PrinterConfig(url: value ?? '', paperMm: _paper).printerUri;
                    return null;
                  } catch (error) {
                    return 'Enter a full CUPS printer queue URL.';
                  }
                },
              ),
              SizedBox(height: compact ? 8 : 12),
              DropdownButtonFormField<int>(
                key: ValueKey('paper-$_paper'),
                initialValue: _paper,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Receipt paper width',
                ),
                items: const [
                  DropdownMenuItem(value: 58, child: Text('58 mm')),
                  DropdownMenuItem(value: 80, child: Text('80 mm')),
                ],
                onChanged: _busy || _loading
                    ? null
                    : (v) => setState(() => _paper = v!),
              ),
              SizedBox(height: compact ? 8 : 12),
              Wrap(
                spacing: compact ? 8 : 12,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const Key('save-printer'),
                    onPressed: _busy || _loading
                        ? null
                        : () => _run(test: false),
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save printer'),
                  ),
                  OutlinedButton.icon(
                    key: const Key('print-test'),
                    onPressed: _busy || _loading
                        ? null
                        : () => _run(test: true),
                    icon: const Icon(Icons.print_outlined),
                    label: const Text('Print Test'),
                  ),
                ],
              ),
              if (_busy)
                Padding(
                  padding: EdgeInsets.only(top: compact ? 8 : 12),
                  child: const LinearProgressIndicator(),
                ),
              if (_message != null)
                Padding(
                  padding: EdgeInsets.only(top: compact ? 8 : 12),
                  child: _failed
                      ? ErrorNotice(message: _message!)
                      : Text(_message!),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
