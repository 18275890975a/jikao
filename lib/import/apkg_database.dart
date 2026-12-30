import 'package:sqlite3/common.dart';

/// An opened SQLite database plus a cleanup routine.
class ApkgDatabase {
  final CommonDatabase db;
  final Future<void> Function() close;

  const ApkgDatabase({required this.db, required this.close});
}
