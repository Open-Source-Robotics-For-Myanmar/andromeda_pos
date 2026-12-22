import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/backup_service.dart';
import '../utils/formatters.dart';
import '../utils/layout.dart';
import 'common_widgets.dart';

class BackupCard extends StatelessWidget {
  const BackupCard({
    required this.service,
    required this.onRestored,
    super.key,
  });
  final BackupService service;
  final VoidCallback? onRestored;

  Future<void> _pickTime(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: service.minutes ~/ 60,
        minute: service.minutes % 60,
      ),
      helpText: 'Daily backup time',
    );
    if (time != null && context.mounted) {
      await service.schedule(
        enabled: true,
        minutes: time.hour * 60 + time.minute,
      );
    }
  }

  Future<void> _restore(BuildContext context) async {
    FocusScope.of(context).unfocus();
    late final names = service.files.list();
    final file = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore database'),
        content: SizedBox(
          width: 520,
          height: 280,
          child: FutureBuilder<List<String>>(
            future: names,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return ErrorNotice(
                  message: 'Cannot list backups. ${snapshot.error}',
                );
              }
              final files = snapshot.data;
              if (files == null) return const LoadingView();
              if (files.isEmpty) {
                return const Center(child: Text('No backups yet.'));
              }
              return ListView.builder(
                itemCount: files.length,
                itemBuilder: (context, index) => ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(files[index]),
                  onTap: () => Navigator.of(context).pop(files[index]),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (file == null || !context.mounted) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Replace the current database?',
      message:
          'Restore $file? This replaces all POS records, including accounts. '
          'A copy of the current database will be saved first. '
          'Sign in again with an account from this backup.',
      confirmLabel: 'Restore',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    if (service.busy) {
      showPosSnack(context, 'A backup is in progress. Please try again.');
      return;
    }
    final navigator = Navigator.of(context, rootNavigator: true);
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const PopScope(
          canPop: false,
          child: AlertDialog(
            content: Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Expanded(child: Text('Restoring database…')),
              ],
            ),
          ),
        ),
      ),
    );
    await service.restore(file);
    if (navigator.mounted) navigator.pop();
    if (!context.mounted || service.error != null) return;
    showPosSnack(context, 'Database restored. Please sign in again.');
    onRestored?.call();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      final due = service.nextBackup;
      final theme = Theme.of(context);
      final compact = useCompactLayout(context);
      return Card(
        elevation: 0,
        child: Padding(
          padding: adaptiveCardPadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Database backups', style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                service.download != null
                    ? 'The seven latest backups stay in this browser. Download important files before clearing site data.'
                    : 'JSON files are stored in ${service.location}/. Keep a separate copy off this device.',
              ),
              const Text(
                'Gallery images are separate. Daily backups run while the app is open and catch up at startup.',
              ),
              SizedBox(height: compact ? 8 : 12),
              Wrap(
                spacing: compact ? 8 : 12,
                runSpacing: compact ? 6 : 8,
                children: [
                  FilledButton.icon(
                    key: const Key('backup-now'),
                    onPressed: service.busy
                        ? null
                        : () async {
                            FocusScope.of(context).unfocus();
                            await service.backupNow();
                            if (context.mounted && service.error == null) {
                              showPosSnack(context, 'Database backup saved.');
                            }
                          },
                    icon: const Icon(Icons.backup_outlined),
                    label: const Text('Back up now'),
                  ),
                  if (onRestored != null &&
                      service.download != null &&
                      service.lastFile != null)
                    OutlinedButton.icon(
                      onPressed: service.busy
                          ? null
                          : () async {
                              try {
                                await service.download!(service.lastFile!);
                              } catch (error) {
                                if (context.mounted) {
                                  showPosSnack(
                                    context,
                                    'Download failed. $error',
                                  );
                                }
                              }
                            },
                      icon: const Icon(Icons.download),
                      label: const Text('Download latest'),
                    ),
                  if (onRestored != null)
                    OutlinedButton.icon(
                      key: const Key('restore-database'),
                      onPressed: service.busy ? null : () => _restore(context),
                      icon: const Icon(Icons.restore),
                      label: const Text('Restore database'),
                    ),
                ],
              ),
              SizedBox(height: compact ? 4 : 8),
              SwitchListTile(
                key: const Key('backup-daily'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Daily backup'),
                subtitle: Text(
                  due == null ? 'Off' : 'Next backup · ${formatDateTime(due)}',
                ),
                value: due != null,
                onChanged: service.busy
                    ? null
                    : (enabled) async {
                        if (enabled) {
                          await _pickTime(context);
                        } else {
                          await service.schedule(
                            enabled: false,
                            minutes: service.minutes,
                          );
                        }
                      },
              ),
              if (due != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: service.busy ? null : () => _pickTime(context),
                    icon: const Icon(Icons.schedule),
                    label: const Text('Change time'),
                  ),
                ),
              if (service.busy) const LinearProgressIndicator(),
              if (service.lastFile != null)
                Text(
                  'Last backup · ${service.lastFile}',
                  style: theme.textTheme.bodySmall,
                ),
              if (service.error != null) ErrorNotice(message: service.error!),
            ],
          ),
        ),
      );
    },
  );
}
