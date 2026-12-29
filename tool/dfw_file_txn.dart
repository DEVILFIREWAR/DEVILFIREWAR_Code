import 'dart:async';
import 'dart:io';

final Map<String, Future<void>> _activeLocks = <String, Future<void>>{};

/// Guards project build writes with both an in-isolate queue and OS file lock.
Future<R> withDfwWorkspaceLock<R>(
  Directory workspace,
  Future<R> Function() task,
) async {
  final key = workspace.resolveSymbolicLinksSync();
  final done = Completer<void>();
  final waiting = _activeLocks[key];
  _activeLocks[key] = done.future;
  final lockPath = File.fromUri(
    workspace.absolute.uri.resolve('build/.dfw_kernel.lock'),
  );
  try {
    if (waiting != null) await waiting;
    await lockPath.parent.create(recursive: true);
    final fp = await lockPath.open(mode: FileMode.append);
    try {
      await fp.lock(FileLock.blockingExclusive);
      return await task();
    } finally {
      await fp.close();
    }
  } finally {
    if (identical(_activeLocks[key], done.future)) {
      _activeLocks.remove(key);
    }
    done.complete();
  }
}

/// Applies file updates via temp-dir staging and restores backups if any rename fails.
void applyTransactionalWrites(Map<File, List<int>> updates) {
  final records = <({File target, Directory tmpDir, File staged, File? orig})>[];
  var swappedCount = 0;
  final retainDirs = <Directory>{};
  try {
    for (final entry in updates.entries) {
      final target = entry.key;
      final alreadyThere = target.existsSync();
      if (alreadyThere && _identicalBytes(target.readAsBytesSync(), entry.value)) {
        continue;
      }
      target.parent.createSync(recursive: true);
      final tmpDir = target.parent.createTempSync('.dfw-txn-');
      final staged = File.fromUri(tmpDir.uri.resolve('next.bin'));
      final orig = alreadyThere ? File.fromUri(tmpDir.uri.resolve('prev.bin')) : null;
      records.add((target: target, tmpDir: tmpDir, staged: staged, orig: orig));
      if (orig != null) {
        target.copySync(orig.path);
        target.copySync(staged.path);
      }
      staged.writeAsBytesSync(entry.value, flush: true);
    }
    for (final rec in records) {
      rec.staged.renameSync(rec.target.path);
      swappedCount++;
    }
  } catch (_) {
    for (final rec in records.take(swappedCount).toList().reversed) {
      try {
        if (rec.orig case final prevFile?) {
          prevFile.renameSync(rec.target.path);
        } else {
          rec.target.deleteSync();
        }
      } on FileSystemException {
        retainDirs.add(rec.tmpDir);
        stderr.writeln(
          'Failed to restore ${rec.target.path}; preserved in ${rec.tmpDir.path}',
        );
      }
    }
    rethrow;
  } finally {
    for (final rec in records) {
      if (retainDirs.contains(rec.tmpDir)) continue;
      try {
        rec.tmpDir.deleteSync(recursive: true);
      } on FileSystemException {
        stderr.writeln('Could not delete temp folder ${rec.tmpDir.path}');
      }
    }
  }
}

bool _identicalBytes(List<int> lhs, List<int> rhs) {
  if (lhs.length != rhs.length) return false;
  for (var idx = 0; idx < lhs.length; idx++) {
    if (lhs[idx] != rhs[idx]) return false;
  }
  return true;
}
