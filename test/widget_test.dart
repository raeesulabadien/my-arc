import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_arc/models/habit_models.dart';
import 'package:my_arc/models/note_item.dart';
import 'package:my_arc/models/task_item.dart';
import 'package:my_arc/services/file_upload_service.dart';
import 'package:my_arc/services/local_store.dart';
import 'package:my_arc/services/nlp_parser.dart';
import 'package:my_arc/services/sound_service.dart';
import 'package:my_arc/services/sync_crypto.dart';
import 'package:my_arc/services/sync_engine.dart';
import 'package:my_arc/services/time_format.dart';
import 'package:my_arc/services/vault_crypto.dart';
import 'package:my_arc/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('NlpTaskParser', () {
    final refNow = DateTime(2026, 12, 23, 10, 0);

    test('parses natural date, time, project, and highlight', () {
      final parsed = NlpTaskParser.parse(
        'Read Quran tomorrow at 6:30am #deen !',
        referenceNow: refNow,
      );
      expect(parsed.cleanTitle, 'Read Quran');
      expect(parsed.dueDate, DateTime(2026, 12, 24));
      expect(parsed.dueTimeMinutes, 6 * 60 + 30);
      expect(parsed.project, 'deen');
      expect(parsed.isHighlight, isTrue);
    });

    test('parses calendar event time range, @location, and suggests event', () {
      final parsed = NlpTaskParser.parse(
        'PDC Class 2pm-3pm @Classroom 3 #study',
        referenceNow: refNow,
      );
      expect(parsed.cleanTitle, 'PDC Class');
      expect(parsed.dueTimeMinutes, 14 * 60);
      expect(parsed.endTimeMinutes, 15 * 60);
      expect(parsed.location, 'Classroom 3');
      expect(parsed.project, 'study');
      expect(parsed.suggestsEvent, isTrue);
    });

    test('extracts inline URL links into quick-open attachments', () {
      final parsed = NlpTaskParser.parse(
        'Order mouse https://example.com/mouse tomorrow #personal',
        referenceNow: refNow,
      );
      expect(parsed.cleanTitle, 'Order mouse');
      expect(parsed.extractedLinks.length, 1);
      expect(parsed.extractedLinks.first.uri, 'https://example.com/mouse');
      expect(parsed.project, 'personal');
    });

    test('parses daily recurrence and 24-hour time', () {
      final parsed = NlpTaskParser.parse(
        'Tidy desk every day 18:15 #home',
        referenceNow: refNow,
      );
      expect(parsed.cleanTitle, 'Tidy desk');
      expect(parsed.recurrence, TaskRecurrence.daily);
      expect(parsed.dueTimeMinutes, 18 * 60 + 15);
      expect(parsed.project, 'home');
    });
  });

  group('ArcTimeFormat', () {
    test('formats 24-hour strings to 12-hour AM/PM', () {
      expect(ArcTimeFormat.fromHHmm('05:30'), '5:30 AM');
      expect(ArcTimeFormat.fromHHmm('13:00'), '1:00 PM');
      expect(ArcTimeFormat.fromHHmm('16:15'), '4:15 PM');
      expect(ArcTimeFormat.fromHHmm('00:05'), '12:05 AM');
    });
  });

  group('VaultCrypto (AES-256-GCM)', () {
    test('encrypts and decrypts journal entries via passphrase and recovery key', () async {
      final setup = await VaultCrypto.createVault('my-secret-passphrase');
      expect(setup.recoveryKeyDisplay.startsWith('ARC-'), isTrue);

      final encrypted = await VaultCrypto.encryptText(
        'Private reflection — Alhamdulillah!',
        setup.vaultKey,
      );
      expect(encrypted.ciphertextB64.contains('Alhamdulillah'), isFalse);

      // Unlock with passphrase
      final keyFromPass = await VaultCrypto.unlockVault(setup.config, 'my-secret-passphrase');
      expect(keyFromPass, isNotNull);
      final clear1 = await VaultCrypto.decryptText(encrypted, keyFromPass!);
      expect(clear1, 'Private reflection — Alhamdulillah!');

      // Unlock with Recovery Key
      final keyFromRec = await VaultCrypto.unlockVault(setup.config, setup.recoveryKeyDisplay);
      expect(keyFromRec, isNotNull);
      final clear2 = await VaultCrypto.decryptText(encrypted, keyFromRec!);
      expect(clear2, 'Private reflection — Alhamdulillah!');

      // Reject wrong passphrase
      final wrong = await VaultCrypto.unlockVault(setup.config, 'wrong-password');
      expect(wrong, isNull);
    });

    test('supports legacy v1 VaultConfig JSON without kdfIterations field', () async {
      final legacySetup = await VaultCrypto.createVault('legacy-pass', iterations: 30000);
      final legacyJson = legacySetup.config.toJson()..remove('kdfIterations');
      final parsed = VaultConfig.fromJson(legacyJson);
      expect(parsed.kdfIterations, 30000);
      final unlocked = await VaultCrypto.unlockVault(parsed, 'legacy-pass');
      expect(unlocked, isNotNull);
    });
  });

  group('SyncEnvelope (Full-Snapshot End-to-End Encryption)', () {
    test('seals and opens full snapshot, hiding all tasks/habits/prayers from Drive', () async {
      final setup = await VaultCrypto.createVault('sync-passphrase-123');
      final snapshot = {
        'app': 'My Arc',
        'tasks': [
          {'id': 't1', 'title': 'Secret medical appointment'}
        ],
        'habits': [
          {'id': 'h1', 'title': 'Quran'}
        ],
      };

      final envelope = await SyncEnvelope.seal(snapshot, setup.vaultKey, setup.config);
      expect(envelope['format'], 'my_arc_sync');
      expect(SyncEnvelope.schemaOf(envelope), SyncEngine.schemaVersion);
      expect(envelope.toString().contains('Secret medical appointment'), isFalse);

      // Unlock on a second device with passphrase
      final remoteCfg = SyncEnvelope.configOf(envelope);
      final unlockedKey = await VaultCrypto.unlockVault(remoteCfg, 'sync-passphrase-123');
      expect(unlockedKey, isNotNull);

      final opened = await SyncEnvelope.open(envelope, unlockedKey!);
      expect(opened, isNotNull);
      expect((opened!['tasks'] as List).first['title'], 'Secret medical appointment');

      // Wrong key cannot decrypt
      final other = await VaultCrypto.createVault('different-passphrase');
      expect(await SyncEnvelope.open(envelope, other.vaultKey), isNull);
    });
  });

  group('SyncEngine (Conflict-Free Merge)', () {
    test('merges offline edits from Android and Fedora by newer updatedAt', () {
      final local = [
        {'id': 't1', 'title': 'Old title', 'updatedAt': '2026-12-23T08:00:00Z'},
        {'id': 't2', 'title': 'Fedora task', 'updatedAt': '2026-12-23T09:00:00Z'},
      ];
      final remote = [
        {'id': 't1', 'title': 'Updated on Android', 'updatedAt': '2026-12-23T10:00:00Z'},
        {'id': 't3', 'title': 'Android task', 'updatedAt': '2026-12-23T09:30:00Z'},
      ];
      final merged = SyncEngine.mergeById(local, remote);
      expect(merged.length, 3);
      final t1 = merged.firstWhere((e) => e['id'] == 't1');
      expect(t1['title'], 'Updated on Android');
    });

    test('preserves uploaded PDF/PPT bytes and encrypted voice audio bytes across backup/restore', () {
      final local = {
        'tasks': [
          {
            'id': 'pdf_task',
            'title': 'Study slides',
            'attachments': [
              {
                'id': 'a1',
                'label': 'Lecture.pptx',
                'uri': 'Lecture.pptx',
                'type': 'file',
                'bytesBase64': 'UEsDBBQAAAAI',
              }
            ],
            'updatedAt': '2026-12-23T10:00:00Z',
          }
        ],
        'encryptedJournal': [
          {
            'id': 'j1',
            'dateKey': '2026-12-23',
            'ciphertextB64': 'encrypted_voice_and_text_blob',
            'nonceB64': 'abc',
            'macB64': 'def',
            'createdAt': '2026-12-23T10:00:00Z',
            'updatedAt': '2026-12-23T10:00:00Z',
          }
        ],
      };
      // Simulate fresh reinstall (empty local) restoring from remote backup
      final restored = SyncEngine.mergeSnapshots({'tasks': [], 'encryptedJournal': []}, local);
      final restoredTasks = restored['tasks'] as List;
      expect(restoredTasks.length, 1);
      expect(restoredTasks.first['attachments'].first['bytesBase64'], 'UEsDBBQAAAAI');
      final restoredJournal = restored['encryptedJournal'] as List;
      expect(restoredJournal.length, 1);
      expect(restoredJournal.first['ciphertextB64'], 'encrypted_voice_and_text_blob');
    });
  });

  group('Recurring Tasks & Today Calm List', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      SoundService.enabled = false;
    });

    test('completing a daily recurring task removes it from Today and schedules tomorrow', () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final tomorrow = today.add(const Duration(days: 1));
      final threeDaysAgo = today.subtract(const Duration(days: 3));

      // Even an overdue daily task advances to tomorrow (not 2 days ago!)
      final overdueDaily = TaskItem(
        id: 'rec_1',
        title: 'Read 10 pages',
        dueDate: threeDaysAgo,
        recurrence: TaskRecurrence.daily,
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      );
      expect(overdueDaily.nextRecurringDueDate(referenceNow: now), tomorrow);

      final store = LocalStore();
      final state = AppState(store);
      await state.init();
      SoundService.enabled = false;

      final added = await state.addTaskFromParsed(
        NlpTaskParser.parse('Morning walk every day #personal'),
      );
      expect(state.todayTasks.any((t) => t.id == added.id), isTrue);

      final res = await state.toggleTaskCompletion(added.id);
      expect(res.completed, isTrue);
      expect(res.nextDueDate, tomorrow);
      expect(res.spawnedNextId, isNotNull);

      // Completed task and tomorrow's occurrence are BOTH off Today's active list
      expect(state.todayTasks.any((t) => t.title == 'Morning walk'), isFalse);
      // Tomorrow's occurrence appears in Upcoming
      expect(state.upcomingTasks.any((t) => t.id == res.spawnedNextId), isTrue);
      // Completed record is tracked for Daily Arc % & collapsed Completed drawer
      expect(state.completedTodayFiltered.any((t) => t.id == added.id), isTrue);

      // Undo restores active task cleanly and removes the spawned tomorrow copy
      await state.undoTaskCompletion(added.id, spawnedNextId: res.spawnedNextId);
      expect(state.todayTasks.any((t) => t.id == added.id), isTrue);
      expect(state.upcomingTasks.any((t) => t.id == res.spawnedNextId), isFalse);
    });

    test('LWW sync never resurrects cleared Namaz prayers or deleted tasks/events', () {
      final local = {
        'tasks': [
          {
            'id': 't1',
            'title': 'Deleted locally',
            'updatedAt': '2026-12-25T12:00:00Z',
            'deletedAt': '2026-12-25T12:00:00Z',
          }
        ],
        'prayerLogs': {
          '2026-12-25': {'Fajr': 'none', 'Dhuhr': 'onTime'},
        },
        'prayerUpdatedAt': {
          '2026-12-25|Fajr': '2026-12-25T12:05:00Z', // Cleared AFTER remote!
          '2026-12-25|Dhuhr': '2026-12-25T11:00:00Z',
        },
      };
      final remote = {
        'tasks': [
          {
            'id': 't1',
            'title': 'Deleted locally',
            'updatedAt': '2026-12-25T10:00:00Z',
            'deletedAt': null,
          }
        ],
        'prayerLogs': {
          '2026-12-25': {'Fajr': 'onTime', 'Dhuhr': 'jamaah'},
        },
        'prayerUpdatedAt': {
          '2026-12-25|Fajr': '2026-12-25T09:00:00Z', // Older remote value
          '2026-12-25|Dhuhr': '2026-12-25T12:10:00Z', // Newer remote value
        },
      };

      final merged = SyncEngine.mergeSnapshots(local, remote);
      final prayers = merged['prayerLogs'] as Map<String, Map<String, String>>;
      // Local cleared Fajr is newer -> MUST stay 'none' (no resurrection!)
      expect(prayers['2026-12-25']!['Fajr'], 'none');
      // Remote Jama'ah Dhuhr is newer -> MUST win!
      expect(prayers['2026-12-25']!['Dhuhr'], 'jamaah');
      // Deleted task stays deleted!
      final tasks = merged['tasks'] as List;
      expect(tasks.first['deletedAt'], '2026-12-25T12:00:00Z');
    });

    test('LWW sync propagates Journal Vault reset and recreation across devices', () {
      // Case 1: Windows has an older vault; Android resets it (vaultConfig: null, newer vaultUpdatedAt)
      final winOld = {
        'vaultConfig': {'passphraseSaltB64': 'OLD_SALT', 'updatedAt': '2026-12-20T10:00:00Z'},
        'vaultUpdatedAt': '2026-12-20T10:00:00Z',
        'encryptedJournal': [
          {'id': 'j1', 'updatedAt': '2026-12-20T11:00:00Z', 'deletedAt': null},
        ],
      };
      final androidReset = {
        'vaultConfig': null,
        'vaultUpdatedAt': '2026-12-26T12:00:00Z',
        'encryptedJournal': [
          {
            'id': 'j1',
            'updatedAt': '2026-12-26T12:00:00Z',
            'deletedAt': '2026-12-26T12:00:00Z',
          },
        ],
      };
      final mergedReset = SyncEngine.mergeSnapshots(winOld, androidReset);
      expect(mergedReset['vaultConfig'], isNull);
      expect(mergedReset['vaultUpdatedAt'], '2026-12-26T12:00:00Z');
      expect((mergedReset['encryptedJournal'] as List).first['deletedAt'], isNotNull);

      // Case 2: Android creates a fresh vault after reset -> Windows adopts Android's new vaultConfig
      final androidNew = {
        'vaultConfig': {'passphraseSaltB64': 'NEW_SALT', 'updatedAt': '2026-12-26T12:05:00Z'},
        'vaultUpdatedAt': '2026-12-26T12:05:00Z',
        'encryptedJournal': [
          {'id': 'j2', 'updatedAt': '2026-12-26T12:06:00Z', 'deletedAt': null},
        ],
      };
      final mergedNew = SyncEngine.mergeSnapshots(winOld, androidNew);
      expect((mergedNew['vaultConfig'] as Map)['passphraseSaltB64'], 'NEW_SALT');
      expect(mergedNew['vaultUpdatedAt'], '2026-12-26T12:05:00Z');
    });
  });

  group('v3 Upgrades: Notes Catcher, Adaptive NLP, Journal Auto-Lock & Search Isolation', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      SoundService.enabled = false;
    });

    test('adaptive NLP parses priorities, relative offsets, and learns keyword -> project habits', () {
      final ref = DateTime(2026, 12, 25, 10, 0); // Friday
      final p = NlpTaskParser.parse(
        'Deploy production hotfix in 2 hours p1 #work !',
        referenceNow: ref,
      );
      expect(p.cleanTitle, 'Deploy production hotfix');
      expect(p.priority, 1);
      expect(p.dueDate, DateTime(2026, 12, 25));
      expect(p.dueTimeMinutes, 12 * 60);
      expect(p.project, 'work');
      expect(p.isHighlight, isTrue);

      final memory = NlpTaskParser.learnFromTask(
        cleanTitle: 'Prepare algorithms homework',
        project: 'study',
        currentMemory: const {},
      );
      expect(memory['algorithms'], 'study');

      final learned = NlpTaskParser.parse(
        'Revise algorithms chapter 4 tomorrow',
        referenceNow: ref,
        learnedMemory: memory,
      );
      expect(learned.project, 'study');
      expect(learned.projectLearnedFromHistory, isTrue);
    });

    test('NoteItem toggles interactive checklists and Web Clipper strips tracking params', () {
      final now = DateTime.now().toUtc();
      final note = NoteItem(
        id: 'n1',
        title: 'Reading Checklist',
        body: '# Chapter 1\n- [ ] First takeaway\n- [x] Second takeaway',
        createdAt: now,
        updatedAt: now,
      );
      expect(note.checklistStats.done, 1);
      expect(note.checklistStats.total, 2);

      final toggled = note.toggleChecklistAtLine(1);
      expect(toggled.checklistStats.done, 2);
      expect(toggled.body.contains('- [x] First takeaway'), isTrue);

      final clipped = FileUploadService.parseWebUrl(
        'https://readwise.io/blog/how-to-remember-books?utm_source=twitter&utm_medium=social&fbclid=12345',
      );
      expect(clipped.cleanUrl, 'https://readwise.io/blog/how-to-remember-books');
      expect(clipped.domain, 'readwise.io');
      expect(clipped.suggestedTitle, 'How to remember books · readwise.io');
    });

    test('Encrypted Journal auto-locks on background and NEVER appears in Global Search', () async {
      final store = LocalStore();
      final state = AppState(store);
      await state.init();
      SoundService.enabled = false;

      // Save a normal note and a private encrypted journal entry
      await state.saveNote(
        title: 'Distributed Systems Clip',
        body: '> Raft consensus leader election notes',
        sourceUrl: 'https://raft.github.io',
        tags: const ['systems'],
      );

      await state.setupJournalVault('strong-passphrase-99');
      expect(state.isVaultUnlocked, isTrue);
      await state.saveJournalEntry(
        title: 'UltraPrivateVaultTitle777',
        body: 'UltraPrivateVaultSecretBody777',
      );
      expect(state.unlockedJournalEntries.length, 1);

      // Global search finds the note, NEVER the private journal entry (even while unlocked!)
      expect(state.searchEverywhere('Consensus').length, 1);
      expect(state.searchEverywhere('UltraPrivateVaultTitle777'), isEmpty);
      expect(state.searchEverywhere('UltraPrivateVaultSecretBody777'), isEmpty);

      // Backgrounding/minimizing the app immediately locks the vault & wipes RAM plaintext
      state.onAppBackgrounded();
      expect(state.isVaultUnlocked, isFalse);
      expect(state.unlockedJournalEntries, isEmpty);
    });

    test('SyncEngine v3 merges notes and learned nlpMemory conflict-free', () {
      final local = {
        'notes': [
          {
            'id': 'n1',
            'title': 'Older local note',
            'body': 'v1',
            'createdAt': '2026-12-25T08:00:00Z',
            'updatedAt': '2026-12-25T08:00:00Z',
          }
        ],
        'nlpMemory': {'calculus': 'study'},
      };
      final remote = {
        'notes': [
          {
            'id': 'n1',
            'title': 'Newer remote note',
            'body': 'v2',
            'createdAt': '2026-12-25T08:00:00Z',
            'updatedAt': '2026-12-25T11:00:00Z',
          }
        ],
        'nlpMemory': {'client': 'work'},
      };
      final merged = SyncEngine.mergeSnapshots(local, remote);
      final notes = merged['notes'] as List;
      expect(notes.first['title'], 'Newer remote note');
      final mem = merged['nlpMemory'] as Map<String, String>;
      expect(mem['calculus'], 'study');
      expect(mem['client'], 'work');
    });
  });

  group('Bidirectional Encrypted Drive Sync, Offline/Retry & Non-Destructive Dedup Prevention', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      SoundService.enabled = false;
      SyncEngine.clearCache();
    });

    test('bidirectional encrypted Drive sync between two isolated synthetic devices', () async {
      String? storedDriveBody;
      var driveFileId = 'mock_drive_file_1';

      final mockClient = MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/drive/v3/files') {
          final files = storedDriveBody == null
              ? <Map<String, dynamic>>[]
              : [
                  {'id': driveFileId, 'name': SyncEngine.syncFileName}
                ];
          return http.Response(jsonEncode({'files': files}), 200);
        }
        if (req.method == 'GET' && req.url.path == '/drive/v3/files/$driveFileId') {
          if (storedDriveBody == null) return http.Response('Not found', 404);
          return http.Response(storedDriveBody!, 200);
        }
        if (req.method == 'POST' && req.url.path == '/upload/drive/v3/files') {
          // Extract JSON body part from multipart upload
          final parts = req.body.split('--my_arc_sync_boundary');
          final jsonPart = parts[2].split('\r\n\r\n').last.trim();
          storedDriveBody = jsonPart;
          return http.Response(jsonEncode({'id': driveFileId}), 200);
        }
        if (req.method == 'PATCH' &&
            req.url.path == '/upload/drive/v3/files/$driveFileId') {
          storedDriveBody = req.body;
          return http.Response(jsonEncode({'id': driveFileId}), 200);
        }
        return http.Response('Unhandled ${req.method} ${req.url}', 500);
      });

      final vault = await VaultCrypto.createVault('synthetic-sync-pass-2026');

      // Device A (Android fixture) uploads encrypted snapshot
      final deviceASnapshot = {
        'app': 'My Arc',
        'tasks': [
          {
            'id': 'starter_task_quran',
            'title': 'Recite Quran — Rubah (¼ Para)',
            'updatedAt': '2026-12-26T08:00:00Z',
          },
          {
            'id': 'android_only_1',
            'title': 'Android offline task',
            'updatedAt': '2026-12-26T09:00:00Z',
          },
        ],
        'events': [
          {
            'id': 'starter_event_pdc',
            'title': 'PDC Class',
            'updatedAt': '2026-12-26T08:00:00Z',
          }
        ],
        'notes': [],
      };
      final sealedA =
          await SyncEnvelope.seal(deviceASnapshot, vault.vaultKey, vault.config);
      final uploadedA =
          await SyncEngine.uploadEnvelope('token_a', sealedA, client: mockClient);
      expect(uploadedA, isTrue);
      expect(storedDriveBody, isNotNull);
      expect(storedDriveBody!.contains('Android offline task'), isFalse);

      // Device B (Windows fixture) fetches, decrypts, merges its own offline task, and uploads back
      SyncEngine.clearCache();
      final fetchedOnB =
          await SyncEngine.fetchRemoteEnvelope('token_b', client: mockClient);
      expect(fetchedOnB, isNotNull);
      final keyOnB = await VaultCrypto.unlockVault(
        SyncEnvelope.configOf(fetchedOnB!),
        'synthetic-sync-pass-2026',
      );
      expect(keyOnB, isNotNull);
      final openedOnB = await SyncEnvelope.open(fetchedOnB, keyOnB!);
      expect(openedOnB, isNotNull);

      final deviceBSnapshot = {
        'app': 'My Arc',
        'tasks': [
          {
            'id': 'starter_task_quran',
            'title': 'Recite Quran — Rubah (¼ Para)',
            'updatedAt': '2026-12-26T07:00:00Z',
          },
          {
            'id': 'windows_only_1',
            'title': 'Windows offline task',
            'updatedAt': '2026-12-26T10:00:00Z',
          },
        ],
        'events': [
          {
            'id': 'starter_event_pdc',
            'title': 'PDC Class',
            'updatedAt': '2026-12-26T07:00:00Z',
          }
        ],
        'notes': [
          {
            'id': 'win_note_1',
            'title': 'Windows Catcher Note',
            'body': 'Synced cleanly back to Android',
            'createdAt': '2026-12-26T10:00:00Z',
            'updatedAt': '2026-12-26T10:00:00Z',
          }
        ],
      };
      final mergedB = SyncEngine.mergeSnapshots(deviceBSnapshot, openedOnB!);
      final mergedTasksB = mergedB['tasks'] as List;
      // Deterministic starter ID prevents duplicating starter_task_quran!
      expect(
        mergedTasksB.where((t) => t['id'] == 'starter_task_quran').length,
        1,
      );
      expect(mergedTasksB.length, 3); // starter + android_only + windows_only

      final sealedB = await SyncEnvelope.seal(
          mergedB, keyOnB, SyncEnvelope.configOf(fetchedOnB));
      expect(
        await SyncEngine.uploadEnvelope('token_b', sealedB, client: mockClient),
        isTrue,
      );

      // Device A fetches back and sees Windows offline task + note
      final fetchedBackA =
          await SyncEngine.fetchRemoteEnvelope('token_a', client: mockClient);
      final openedBackA = await SyncEnvelope.open(fetchedBackA!, vault.vaultKey);
      expect(
        (openedBackA!['tasks'] as List)
            .any((t) => t['id'] == 'windows_only_1'),
        isTrue,
      );
      expect(
        (openedBackA['notes'] as List).any((n) => n['id'] == 'win_note_1'),
        isTrue,
      );
    });

    test('Drive HTTP 401 triggers DriveUnauthorizedException and HTTP 500 never wipes remote',
        () async {
      final client401 = MockClient((_) async => http.Response('Unauthorized', 401));
      await expectLater(
        () => SyncEngine.fetchRemoteEnvelope('expired_token', client: client401),
        throwsA(isA<DriveUnauthorizedException>()),
      );

      final client500 = MockClient((_) async => http.Response('Server Error', 500));
      await expectLater(
        () => SyncEngine.fetchRemoteEnvelope('token', client: client500),
        throwsException,
      );
    });

    test('deterministic intro IDs, deletion tombstones & recurring spawns never resurrect deleted items',
        () async {
      // Fresh device seeds clean introductory items with epoch-old timestamps
      SoundService.testSilentOverride = true;
      final s1 = AppState(LocalStore());
      await s1.init();
      expect(s1.activeTasks.any((t) => t.id == 'intro_task_welcome'), isTrue);

      // Deleting intro task sets BOTH deletedAt and updatedAt so a fresh install NEVER resurrects it!
      await s1.deleteTask('intro_task_welcome');
      expect(s1.activeTasks.any((t) => t.id == 'intro_task_welcome'), isFalse);
      final deletedSnapshot = s1.buildSnapshotMap();

      // Simulate a brand-new second device freshly seeding intro_task_welcome (epoch 2025-01-01)
      SharedPreferences.setMockInitialValues({});
      final s2 = AppState(LocalStore());
      await s2.init();
      final merged = SyncEngine.mergeSnapshots(s2.buildSnapshotMap(), deletedSnapshot);
      final mergedIntro = (merged['tasks'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((t) => t['id'] == 'intro_task_welcome');
      expect(mergedIntro['deletedAt'], isNotNull);

      // Completing a recurring task produces deterministic next-day ID
      final recTask = await s2.addTaskFromParsed(
        NlpTaskParser.parse('Morning walk daily today'),
      );
      final res = await s2.toggleTaskCompletion(recTask.id);
      expect(res.spawnedNextId, startsWith('${recTask.id}_rec_'));

      // Existing distinct user records with identical titles are NEVER silently deleted during merge
      final existingUserLocal = {
        'tasks': [
          {
            'id': 'legacy_user_uuid_1',
            'title': 'Daily reading',
            'updatedAt': '2026-12-26T08:00:00Z',
          },
          {
            'id': 'legacy_user_uuid_2',
            'title': 'Daily reading',
            'updatedAt': '2026-12-26T08:05:00Z',
          },
        ],
      };
      final mergedExisting = SyncEngine.mergeSnapshots(existingUserLocal, {'tasks': []});
      expect((mergedExisting['tasks'] as List).length, 2);
    });

    test('Inbox default, Overdue reschedule, Skip recurring occurrence & nav history work cleanly',
        () async {
      final state = AppState(LocalStore());
      await state.init();
      SoundService.enabled = false;

      // 1. Capture without date/time/recurrence defaults to Inbox (dueDate == null)
      final inboxTask = await state.addTaskFromParsed(
        NlpTaskParser.parse('Buy desk lamp #home'),
      );
      expect(inboxTask.dueDate, isNull);
      expect(state.inboxTasks.any((t) => t.id == inboxTask.id), isTrue);
      expect(state.todayDueTasks.any((t) => t.id == inboxTask.id), isFalse);

      // 2. Overdue task reschedule moves it cleanly to Today
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      await state.updateTask(
        inboxTask.copyWith(
          dueDate: DateTime(yesterday.year, yesterday.month, yesterday.day),
        ),
      );
      expect(state.overdueTasks.any((t) => t.id == inboxTask.id), isTrue);
      final moved = await state.rescheduleOverdueToToday();
      expect(moved, 1);
      expect(state.overdueTasks.any((t) => t.id == inboxTask.id), isFalse);
      expect(state.todayDueTasks.any((t) => t.id == inboxTask.id), isTrue);

      // 3. Skip recurring occurrence advances due date without completing or deleting series
      final dailyTask = await state.addTaskFromParsed(
        NlpTaskParser.parse('Read 10 pages daily today'),
      );
      final next = await state.skipRecurringOccurrence(dailyTask.id);
      expect(next, isNotNull);
      final updatedDaily =
          state.activeTasks.firstWhere((t) => t.id == dailyTask.id);
      expect(updatedDaily.isCompleted, isFalse);
      expect(updatedDaily.recurrence, TaskRecurrence.daily);
      expect(updatedDaily.dueDate, next);

      // 4. Navigation history returns cleanly
      state.selectPrimaryDestination(AppDestination.today);
      state.setDestination(AppDestination.habits);
      expect(state.destination, AppDestination.habits);
      expect(state.goBack(), isTrue);
      expect(state.destination, AppDestination.today);
    });

    test('Cold-restart persistence preserves tasks, notes, habits, prayers & locked encrypted journal',
        () async {
      SoundService.testSilentOverride = true;
      final s1 = AppState(LocalStore());
      await s1.init();

      final today = DateTime.now();
      await s1.addTaskFromParsed(NlpTaskParser.parse('Persistent inbox capture #work'));
      await s1.saveNote(title: 'Persisted Catcher Note', body: '- [ ] Check persistence');
      await s1.togglePrayerQuick(today, 'Fajr');
      await s1.logHabitProgress('intro_habit_checkin', 1);
      await s1.setupJournalVault('restart-test-pass');
      await s1.saveJournalEntry(
        title: 'Private Night Reflection',
        body: 'Encrypted across restart.',
      );

      // Simulate full app restart with a fresh AppState instance over the same LocalStore
      final s2 = AppState(LocalStore());
      await s2.init();

      expect(s2.inboxTasks.any((t) => t.title == 'Persistent inbox capture'), isTrue);
      expect(s2.allActiveNotesUnfiltered.any((n) => n.title == 'Persisted Catcher Note'), isTrue);
      expect(s2.prayerStatusFor(today, 'Fajr'), isNot(PrayerStatus.none));
      expect(s2.habitAllTimeTotal('intro_habit_checkin'), 1);

      // Journal must start locked after restart and never leak plaintext into search
      expect(s2.isVaultConfigured, isTrue);
      expect(s2.isVaultUnlocked, isFalse);
      expect(s2.searchEverywhere('Private Night Reflection').isEmpty, isTrue);

      // Unlocking with the passphrase restores the encrypted journal entry cleanly
      expect(await s2.unlockJournalVault('restart-test-pass'), isTrue);
      expect(
        s2.unlockedJournalEntries.any((e) => e.title == 'Private Night Reflection'),
        isTrue,
      );
    });
  });
}
