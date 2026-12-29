import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

final _dataFile = RegExp(
  r'^(profiles/[A-Za-z0-9_-]+\.yaml|scripts/[A-Za-z0-9_-]+\.js)$',
);
final _identifier = RegExp(r'^[A-Za-z0-9_-]+$');

bool validBackupId(String value) => _identifier.hasMatch(value);

Future<void> extractBackupFiles(Archive archive, Directory destination) async {
  final names = <String>{};
  var remaining = 512 * 1024 * 1024;
  if (archive.files.length > 10000) {
    throw const FormatException('Too many backup entries');
  }
  for (final file in archive.files) {
    final name = file.name;
    if (file.isSymbolicLink || !names.add(name.toLowerCase())) {
      throw const FormatException('Invalid backup entry');
    }
    if (file.isDirectory) continue;
    if (name != 'config.json' &&
        name != 'database.sqlite' &&
        !_dataFile.hasMatch(name)) {
      throw const FormatException('Unsupported backup entry');
    }
    if (file.size < 0 || file.size > remaining) {
      throw const FormatException('Backup too large');
    }
    remaining -= file.size;
  }
  if (await FileSystemEntity.type(destination.path, followLinks: false) !=
      FileSystemEntityType.notFound) {
    throw const FormatException('Restore directory in use');
  }
  await destination.create();
  for (final file in archive.files.where((entry) => entry.isFile)) {
    final path = p.joinAll([destination.path, ...p.posix.split(file.name)]);
    await File(path).parent.create(recursive: true);
    final output = OutputFileStream(path);
    try {
      file.writeContent(output);
      if (output.length != file.size) {
        throw const FormatException('Invalid backup size');
      }
    } finally {
      await output.close();
    }
  }
}
