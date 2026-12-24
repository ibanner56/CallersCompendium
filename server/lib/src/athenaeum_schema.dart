class AthenaeumTableSchema {
  const AthenaeumTableSchema(this.name, this.columns, {this.tableConstraint});

  final String name;
  final Map<String, String> columns;
  final String? tableConstraint;

  String createSql() {
    final definitions = [
      for (final entry in columns.entries) '${entry.key} ${entry.value}',
    ];
    if (tableConstraint != null) definitions.add(tableConstraint!);
    return '''
CREATE TABLE IF NOT EXISTS $name (
  ${definitions.join(',\n  ')}
)
''';
  }
}

const List<AthenaeumTableSchema> athenaeumTableSchemas = [
  AthenaeumTableSchema('stores', {
    'id_key': 'TEXT PRIMARY KEY',
    'epoch': 'TEXT NOT NULL',
    'created_at': 'INTEGER NOT NULL',
    'last_seen': 'INTEGER NOT NULL',
    'bytes_used': 'INTEGER NOT NULL',
  }),
  AthenaeumTableSchema('manifests', {
    'id_key': 'TEXT NOT NULL',
    'epoch': 'TEXT NOT NULL',
    'device_id': 'TEXT NOT NULL',
    'etag': 'TEXT NOT NULL',
    'written_at': 'INTEGER NOT NULL',
    'body': 'BLOB NOT NULL',
  }, tableConstraint: 'PRIMARY KEY (id_key, epoch, device_id)'),
  // One row per blob hash a stored manifest names, read from `records` when
  // the manifest is written so GC need not decode manifest bodies (#1910).
  AthenaeumTableSchema('manifest_refs', {
    'id_key': 'TEXT NOT NULL',
    'epoch': 'TEXT NOT NULL',
    'device_id': 'TEXT NOT NULL',
    'hash': 'TEXT NOT NULL',
  }, tableConstraint: 'PRIMARY KEY (id_key, epoch, device_id, hash)'),
  // The manifest etag each device's `manifest_refs` rows were read from. A
  // manifest whose etag differs, or that has no row, is unindexed: written
  // before the index existed, or by an earlier server image after a rollback.
  AthenaeumTableSchema('indexed_manifests', {
    'id_key': 'TEXT NOT NULL',
    'epoch': 'TEXT NOT NULL',
    'device_id': 'TEXT NOT NULL',
    'etag': 'TEXT NOT NULL',
  }, tableConstraint: 'PRIMARY KEY (id_key, epoch, device_id)'),
  AthenaeumTableSchema('blob_refs', {
    'id_key': 'TEXT NOT NULL',
    'epoch': 'TEXT NOT NULL',
    'hash': 'TEXT NOT NULL',
    'size': 'INTEGER NOT NULL',
    'uploaded_at': 'INTEGER NOT NULL',
  }, tableConstraint: 'PRIMARY KEY (id_key, epoch, hash)'),
  AthenaeumTableSchema('deletion_jobs', {
    'id_key': 'TEXT NOT NULL',
    'epoch': 'TEXT NOT NULL',
    'queued_at': 'INTEGER NOT NULL',
  }, tableConstraint: 'PRIMARY KEY (id_key, epoch)'),
  AthenaeumTableSchema('blob_deletion_jobs', {
    'id_key': 'TEXT NOT NULL',
    'epoch': 'TEXT NOT NULL',
    'hash': 'TEXT NOT NULL',
    'queued_at': 'INTEGER NOT NULL',
  }, tableConstraint: 'PRIMARY KEY (id_key, epoch, hash)'),
  // Sync IDs the operator has suspended (spec §7.6). A row outlives the
  // deletion of the ID's store, so the ID stays refused until it is lifted. The
  // operator can name a row by its number without holding the ID;
  // AUTOINCREMENT, so a lifted suspension's number never names another.
  AthenaeumTableSchema('suspended_stores', {
    'number': 'INTEGER PRIMARY KEY AUTOINCREMENT',
    'id_key': 'TEXT NOT NULL UNIQUE',
    'suspended_at': 'INTEGER NOT NULL',
  }),
];

const List<AthenaeumTableSchema> breakGlassTableSchemas = [
  AthenaeumTableSchema('break_glass_access', {
    'id_key': 'TEXT',
    'accessed_at': 'INTEGER NOT NULL',
  }),
  // What one `--break-glass` invocation read: a manifest (`device_id`) or a
  // blob (`hash`), in `epoch`. Written with its `break_glass_access` row before
  // any byte is read. Never holds content. The retention sweep nulls every
  // column but `kind` and `accessed_at` with the access row's `id_key`.
  AthenaeumTableSchema('break_glass_reads', {
    'kind': 'TEXT NOT NULL',
    'id_key': 'TEXT',
    'epoch': 'TEXT',
    'device_id': 'TEXT',
    'hash': 'TEXT',
    'accessed_at': 'INTEGER NOT NULL',
  }),
];

const List<AthenaeumTableSchema> diagnosticTableSchemas = [
  AthenaeumTableSchema('diagnostic_events', {
    'status': 'INTEGER NOT NULL',
    'id_key': 'TEXT',
    'hash': 'TEXT',
    'recorded_at': 'INTEGER NOT NULL',
  }),
];

List<String> get serverSqliteFields => [
  for (final table in athenaeumTableSchemas)
    for (final column in table.columns.keys) '${table.name}.$column',
];

List<String> get serverBreakGlassSqliteFields => [
  for (final table in breakGlassTableSchemas)
    for (final column in table.columns.keys) '${table.name}.$column',
];

List<String> get serverDiagnosticSqliteFields => [
  for (final table in diagnosticTableSchemas)
    for (final column in table.columns.keys) '${table.name}.$column',
];

const List<String> serverFilesystemFields = ['blob_files.body'];
