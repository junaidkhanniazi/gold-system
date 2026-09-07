import 'dart:convert';
import 'dart:io';

import 'package:assan_jewel/database/db_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Regression cover for the desktop "unable to open database file (code 14)"
/// outage: the installer-recorded folder can be unreadable/unwritable for the
/// account that actually runs the app, and the app must degrade instead of
/// failing login outright.
void main() {
  group('decodeConfigBytes', () {
    test('reads a plain ASCII path', () {
      expect(
        DatabaseService.decodeConfigBytes(utf8.encode(r'C:\Users\Sam\Documents\DB')),
        r'C:\Users\Sam\Documents\DB',
      );
    });

    test('strips a UTF-8 BOM', () {
      final bytes = <int>[0xEF, 0xBB, 0xBF, ...utf8.encode(r'C:\DB')];
      expect(DatabaseService.decodeConfigBytes(bytes), r'C:\DB');
    });

    test('decodes UTF-16LE with a BOM', () {
      final bytes = <int>[0xFF, 0xFE];
      for (final c in r'C:\DB'.codeUnits) {
        bytes..add(c & 0xFF)..add(c >> 8);
      }
      expect(DatabaseService.decodeConfigBytes(bytes), r'C:\DB');
    });

    test('decodes UTF-16LE written without a BOM', () {
      // NSIS FileWriteUTF16LE emits ASCII interleaved with NULs. Decoding this
      // as UTF-8 would yield a NUL-riddled path that sqlite cannot open.
      final bytes = <int>[];
      for (final c in r'C:\DB'.codeUnits) {
        bytes..add(c & 0xFF)..add(c >> 8);
      }
      final decoded = DatabaseService.decodeConfigBytes(bytes);
      expect(decoded, r'C:\DB');
      expect(decoded.contains('\u0000'), isFalse);
    });

    test('does not throw on invalid UTF-8 from a legacy ANSI codepage', () {
      final bytes = <int>[0x43, 0x3A, 0x5C, 0xE9, 0xF1, 0x5C, 0x44, 0x42];
      expect(() => DatabaseService.decodeConfigBytes(bytes), returnsNormally);
      expect(DatabaseService.decodeConfigBytes(bytes), isNotEmpty);
    });
  });

  group('isUsableDbDir', () {
    late Directory tmp;

    setUp(() => tmp = Directory.systemTemp.createTempSync('dbpath_test'));
    tearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {/* best effort */}
    });

    test('accepts a writable directory and creates it when missing', () async {
      final target = p.join(tmp.path, 'nested', 'Database');
      expect(Directory(target).existsSync(), isFalse);

      expect(await DatabaseService().isUsableDbDir(target), isTrue);
      expect(Directory(target).existsSync(), isTrue);
    });

    test('leaves no probe file behind', () async {
      expect(await DatabaseService().isUsableDbDir(tmp.path), isTrue);
      final leftovers = tmp
          .listSync()
          .where((e) => p.basename(e.path).startsWith('.assanjewel_write_probe'))
          .toList();
      expect(leftovers, isEmpty);
    });

    test('rejects a read-only directory instead of reporting success', () async {
      // Root can write into a 0500 directory, which would make this vacuous.
      if (Platform.isWindows || Platform.environment['USER'] == 'root') {
        return;
      }
      final locked = Directory(p.join(tmp.path, 'locked'))..createSync();
      Process.runSync('chmod', ['500', locked.path]);
      addTearDown(() => Process.runSync('chmod', ['700', locked.path]));

      expect(await DatabaseService().isUsableDbDir(locked.path), isFalse);
    });

    test('rejects a path shadowed by an existing file', () async {
      final asFile = File(p.join(tmp.path, 'notadir'))..writeAsStringSync('x');
      expect(await DatabaseService().isUsableDbDir(asFile.path), isFalse);
    });
  });
}
