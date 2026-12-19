import 'dart:io';

/// Deletes a test's folder. A save the app started may still be writing into it (real file writes go on
/// after the test's fake clock stops), so a folder that is not empty yet is tried again a little later.
Future<void> deleteTestDir(Directory dir) async {
  for (var i = 0;; i++) {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      return;
    } on FileSystemException {
      if (i == 20) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }
}
