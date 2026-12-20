import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'json_pos_repository.dart';
import 'pos_repository.dart';

const legacyBackupDirectory = '/tmp/json_backup';

abstract interface class BackupFiles {
  Future<List<String>> list();
  Future<String> read(String name);
  Future<String> write(String json, DateTime timestamp);
}

/// One scheduler per running POS, including while the login screen is open.
class BackupService extends ChangeNotifier {
  BackupService(
    this._repository,
    this.files,
    this._settings, {
    DateTime Function()? now,
    this.location = 'json_backup',
    this.download,
  }) : _now = now ?? DateTime.now;

  final JsonPosRepository _repository;
  final BackupFiles files;
  final String location;
  final Future<void> Function(String name)? download;
  final JsonStorage _settings;
  final DateTime Function() _now;
  Timer? _timer;
  bool _disposed = false;
  bool _busy = false;
  int _minutes = 18 * 60;
  DateTime? _due;
  String? _lastFile;
  String? _error;

  bool get busy => _busy;
  int get minutes => _minutes;
  DateTime? get nextBackup => _due;
  String? get lastFile => _lastFile;
  String? get error => _error;

  Future<void> start() async {
    try {
      final raw = await _settings.read();
      if (raw == null || _disposed) return;
      final prefs = jsonDecode(raw) as Map<String, dynamic>;
      final minutes = prefs['minutes'] as int;
      if (minutes < 0 || minutes >= 1440) {
        throw const FormatException('Invalid backup time.');
      }
      _minutes = minutes;
      if (prefs['next'] != null) {
        _due = DateTime.parse(prefs['next'] as String).toLocal();
      }
      _lastFile = prefs['lastFile'] as String?;
    } catch (error) {
      _error = 'Cannot read the backup schedule. $error';
    }
    _arm();
    await _checkSchedule();
    if (!_disposed) notifyListeners();
  }

  DateTime _next(int minutes) {
    final now = _now();
    DateTime at(int day) =>
        DateTime(now.year, now.month, day, minutes ~/ 60, minutes % 60);
    final today = at(now.day);
    return today.isAfter(now) ? today : at(now.day + 1);
  }

  Future<void> _persist(int minutes, DateTime? due) async {
    await _settings.write(
      jsonEncode({
        'minutes': minutes,
        'next': due?.toIso8601String(),
        'lastFile': _lastFile,
      }),
    );
    _minutes = minutes;
    _due = due;
  }

  Future<void> schedule({required bool enabled, required int minutes}) =>
      _run(() async {
        RangeError.checkValueInInterval(minutes, 0, 1439);
        await _persist(minutes, enabled ? _next(minutes) : null);
        _arm();
      });

  void _arm() {
    _timer?.cancel();
    if (_disposed || _due == null) return;
    // Check wall time after suspend or a change to the device clock.
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _checkSchedule(),
    );
  }

  Future<void> _checkSchedule() async {
    final due = _due;
    if (_disposed || _busy || due == null || _now().isBefore(due)) return;
    await _run(() => _backup(scheduled: true));
  }

  Future<void> backupNow() => _run(() => _backup(scheduled: false));

  Future<void> _backup({required bool scheduled}) async {
    _lastFile = await files.write(await _repository.exportJson(), _now());
    if (scheduled) _due = _next(_minutes);
    await _persist(_minutes, _due);
  }

  Future<void> restore(String name) => _run(() async {
    final json = await files.read(name);
    await _repository.restoreJson(
      json,
      saveCurrent: (current) async {
        _lastFile = await files.write(current, _now());
      },
    );
  });

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || _disposed) return;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
    } catch (error) {
      _error = error is FormatException ? error.message : error.toString();
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
