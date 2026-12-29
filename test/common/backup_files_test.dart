import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:fl_clash/common/backup_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temp;
  late Directory destination;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('flclash-backup-test');
    destination = Directory('${temp.path}/restore');
  });
  tearDown(() async {
    await temp.delete(recursive: true);
  });

  test('restores standard backup files to a fresh directory', () async {
    final archive = Archive();
    for (final name in [
      'config.json',
      'database.sqlite',
      'profiles/123.yaml',
      'scripts/123.js',
    ]) {
      archive.addFile(ArchiveFile.string(name, 'sample'));
    }
    final decoded = ZipDecoder().decodeBytes(ZipEncoder().encode(archive));
    await extractBackupFiles(decoded, destination);
    expect(
      await File('${destination.path}/profiles/123.yaml').readAsString(),
      'sample',
    );
    await expectLater(
      extractBackupFiles(decoded, destination),
      throwsFormatException,
    );
  });
  test('rejects unexpected data before any extraction', () async {
    final archive = Archive()
      ..addFile(ArchiveFile.string('config.json', '{}'))
      ..addFile(ArchiveFile.string('unknown.txt', 'sample'));
    await expectLater(
      extractBackupFiles(archive, destination),
      throwsFormatException,
    );
    expect(await destination.exists(), isFalse);
    expect(validBackupId('id-01'), isTrue);
    expect(validBackupId('folder/file'), isFalse);
  });
}
