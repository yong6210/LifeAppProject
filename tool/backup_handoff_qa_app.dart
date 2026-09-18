// Native dialog probe for a disposable dev simulator/emulator only.
// Uses synthetic bytes and in-memory settings; never opens the application DB.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:life_app/features/timer/timer_controller.dart';
import 'package:life_app/features/timer/timer_plan.dart';
import 'package:life_app/features/timer/timer_state.dart';
import 'package:life_app/models/settings.dart';
import 'package:life_app/providers/backup_providers.dart';
import 'package:life_app/providers/online_services_policy.dart';
import 'package:life_app/providers/settings_providers.dart';
import 'package:life_app/services/backup/backup_service.dart';
import 'package:life_app/services/backup/encryption_key_manager.dart';
import 'package:path_provider/path_provider.dart';

// Public test key; synthetic data only.
const _code =
    '01234567-89ABCDEF-01234567-89ABCDEF-01234567-89ABCDEF-01234567-89ABCDEF';
const _payload = 'LifeApp synthetic handoff fixture';

class _MemorySettings implements BackupSettingsDataSource {
  final settings = Settings();
  @override
  Future<Settings> ensure() async => settings;
  @override
  Future<void> update(void Function(Settings) mutate) async => mutate(settings);
}

class _NoKey implements SecureStorage {
  @override
  Future<String?> read({required String key}) async => null;
  @override
  Future<void> write({required String key, required String? value}) async {
    throw StateError('Portable fixture must not persist a key');
  }
}

class _IdleTimer extends TimerController {
  @override
  TimerState build() => TimerState.idle(
      plan: TimerPlanFactory.createPlan('focus', Settings()),
      soundEnabled: false);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const policy = OnlineServicesPolicy.fromEnvironment();
  if (!const bool.fromEnvironment('LIFEAPP_HANDOFF_QA') ||
      const String.fromEnvironment('FLAVOR') != 'dev' ||
      policy.requiresFirebase ||
      policy.purchases) {
    runApp(const MaterialApp(home: Text('QA disabled')));
    return;
  }
  final settings = _MemorySettings();
  var restored = false;
  final service = BackupService(
    keyManager: EncryptionKeyManager(storage: _NoKey()),
    settingsDataSource: settings,
    readDatabaseBytes: () async => Uint8List.fromList(utf8.encode(_payload)),
    restoreDatabaseBytes: (bytes) async {
      if (utf8.decode(bytes) != _payload) throw StateError('Wrong fixture');
      restored = true;
    },
  );
  final docs = await getApplicationDocumentsDirectory();
  final qa = await Directory('${docs.path}/backup_handoff_qa').create();
  final fixture = await service.createEncryptedBackup(recoveryCode: _code);
  await fixture.copy('${qa.path}/synthetic.lifeappbackup');
  runApp(ProviderScope(overrides: [
    backupServiceProvider.overrideWith((ref) async => service),
    settingsFutureProvider.overrideWith((ref) => settings.ensure()),
    timerControllerProvider.overrideWith(_IdleTimer.new),
    onlineServicesPolicyProvider.overrideWithValue(policy),
  ], child: MaterialApp(home: _Probe(qa: qa, restored: () => restored))));
}

class _Probe extends ConsumerStatefulWidget {
  const _Probe({required this.qa, required this.restored});
  final Directory qa;
  final bool Function() restored;
  @override
  ConsumerState<_Probe> createState() => _ProbeState();
}

class _ProbeState extends ConsumerState<_Probe> {
  String status = 'Ready: synthetic fixture only';
  Future<void> record(String action, Object result) async {
    final value = {
      'action': action,
      'result': '$result',
      'restored': widget.restored()
    };
    await File('${widget.qa.path}/$action.json')
        .writeAsString(jsonEncode(value));
    if (mounted) setState(() => status = '$action: $result');
  }

  @override
  Widget build(BuildContext context) {
    final ready = !ref.watch(backupControllerProvider).isLoading;
    return Scaffold(
        appBar: AppBar(title: const Text('Native backup QA')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Text(
                'No application DB. No personal data. Public synthetic code.'),
            Text(status),
            ElevatedButton(
              onPressed: !ready
                  ? null
                  : () async {
                      await ref
                          .read(backupControllerProvider.notifier)
                          .performBackup(
                            requestRecoveryCode: () async => _code,
                            sharePositionOrigin: () =>
                                const Rect.fromLTWH(24, 100, 100, 50),
                            confirmSaved: (_) async => true,
                          );
                      await record('save', ref.read(backupControllerProvider));
                    },
              child: const Text('Save file locally'),
            ),
            ElevatedButton(
                onPressed: !ready
                    ? null
                    : () async {
                        try {
                          await FilePicker.platform.pickFiles(
                              type: FileType.custom,
                              allowedExtensions: ['lifeappbackup']);
                          await record('legacy-filter', 'returned');
                        } catch (error) {
                          await record('legacy-filter', error);
                        }
                      },
                child: const Text('Probe old extension filter')),
            ElevatedButton(
                onPressed: !ready
                    ? null
                    : () async {
                        await ref
                            .read(backupControllerProvider.notifier)
                            .performBackup(
                              share: true,
                              requestRecoveryCode: () async => _code,
                              sharePositionOrigin: () {
                                final box =
                                    context.findRenderObject()! as RenderBox;
                                return box.localToGlobal(Offset.zero) &
                                    box.size;
                              },
                              confirmSaved: (_) async => false,
                            );
                        await record(
                            'share', ref.read(backupControllerProvider));
                      },
                child: const Text('Open real share sheet')),
            ElevatedButton(
                onPressed: !ready
                    ? null
                    : () async {
                        await ref
                            .read(backupControllerProvider.notifier)
                            .performRestore(
                              requestRecoveryCode: () async => _code,
                              confirm: (_) async => true,
                            );
                        await record(
                            'restore', ref.read(backupControllerProvider));
                      },
                child: const Text('Restore through real picker')),
          ]),
        ));
  }
}
