import 'dart:convert';

class Note {
  const Note({
    required this.id,
    required this.title,
    required this.body,
    required this.folder,
    required this.tags,
    required this.createdAt,
    required this.updatedAt,
    this.pinned = false,
    this.trashed = false,
  });

  final String id;
  final String title;
  final String body;
  final String folder;
  final List<String> tags;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool pinned;
  final bool trashed;

  Note copyWith({
    String? title,
    String? body,
    String? folder,
    List<String>? tags,
    DateTime? updatedAt,
    bool? pinned,
    bool? trashed,
  }) => Note(
        id: id,
        title: title ?? this.title,
        body: body ?? this.body,
        folder: folder ?? this.folder,
        tags: tags ?? this.tags,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        pinned: pinned ?? this.pinned,
        trashed: trashed ?? this.trashed,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'folder': folder,
        'tags': tags,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'pinned': pinned,
        'trashed': trashed,
      };

  factory Note.fromJson(Map<String, dynamic> json) => Note(
        id: (json['id'] ?? DateTime.now().microsecondsSinceEpoch.toString()).toString(),
        title: (json['title'] ?? 'Untitled note').toString(),
        body: _legacyHtmlToText((json['body'] ?? json['content'] ?? '').toString()),
        folder: _legacyFolder((json['folder'] ?? 'Personal').toString()),
        tags: _readTags(json['tags']),
        createdAt: _readDate(json['createdAt'] ?? json['updatedAt']),
        updatedAt: _readDate(json['updatedAt'] ?? json['createdAt']),
        pinned: json['pinned'] as bool? ?? false,
        trashed: json['trashed'] as bool? ?? false,
      );

  static String encodeAll(List<Note> notes) => jsonEncode(notes.map((n) => n.toJson()).toList());

  static List<Note> decodeAll(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((e) => Note.fromJson(e as Map<String, dynamic>)).toList();
  }
}

class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    required this.noteId,
    required this.dueAt,
    this.repeat = 'Never',
    this.enabled = true,
    this.soundUri,
    this.soundLabel = 'Automatic',
    this.vibrate = true,
  });

  final String id;
  final String title;
  final String noteId;
  final DateTime dueAt;
  final String repeat;
  final bool enabled;
  final String? soundUri;
  final String soundLabel;
  final bool vibrate;

  Reminder copyWith({
    DateTime? dueAt,
    bool? enabled,
    String? repeat,
    String? soundUri,
    String? soundLabel,
    bool? vibrate,
    bool clearSound = false,
  }) => Reminder(
        id: id,
        title: title,
        noteId: noteId,
        dueAt: dueAt ?? this.dueAt,
        repeat: repeat ?? this.repeat,
        enabled: enabled ?? this.enabled,
        soundUri: clearSound ? null : soundUri ?? this.soundUri,
        soundLabel: clearSound ? 'Automatic' : soundLabel ?? this.soundLabel,
        vibrate: vibrate ?? this.vibrate,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'noteId': noteId,
        'dueAt': dueAt.toIso8601String(),
        'repeat': repeat,
        'enabled': enabled,
        'soundUri': soundUri,
        'soundLabel': soundLabel,
        'vibrate': vibrate,
      };

  factory Reminder.fromJson(Map<String, dynamic> json) => Reminder(
        id: (json['id'] ?? DateTime.now().microsecondsSinceEpoch.toString()).toString(),
        title: (json['title'] ?? 'Reminder').toString(),
        noteId: (json['noteId'] ?? '').toString(),
        dueAt: _readDate(json['dueAt'] ?? json['triggerAt']),
        repeat: (json['repeat'] ?? 'Never').toString(),
        enabled: json['enabled'] as bool? ?? true,
        soundUri: json['soundUri']?.toString(),
        soundLabel: (json['soundLabel'] ?? 'Automatic').toString(),
        vibrate: json['vibrate'] as bool? ?? true,
      );

  static String encodeAll(List<Reminder> items) => jsonEncode(items.map((r) => r.toJson()).toList());

  static List<Reminder> decodeAll(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((e) => Reminder.fromJson(e as Map<String, dynamic>)).toList();
  }
}


class SpreadsheetBook {
  const SpreadsheetBook({
    required this.id,
    required this.title,
    required this.cells,
    required this.updatedAt,
    this.cellStyles = const {},
    this.columnWidths = const {},
    this.rowHeights = const {},
    this.workbookId,
    this.workbookTitle,
  });

  final String id;
  /// The visible worksheet tab name (for example, Sheet1).
  final String title;
  /// Shared identifier and title for all worksheets in one workbook.
  /// Null values are interpreted as a legacy one-sheet workbook.
  final String? workbookId;
  final String? workbookTitle;
  final Map<String, String> cells;
  final Map<String, Map<String, dynamic>> cellStyles;
  final Map<String, double> columnWidths;
  final Map<String, double> rowHeights;
  final DateTime updatedAt;

  String get parentId => workbookId ?? id;
  String get parentTitle => workbookTitle ?? title;

  SpreadsheetBook copyWith({
    String? title,
    String? workbookId,
    String? workbookTitle,
    Map<String, String>? cells,
    Map<String, Map<String, dynamic>>? cellStyles,
    Map<String, double>? columnWidths,
    Map<String, double>? rowHeights,
    DateTime? updatedAt,
  }) => SpreadsheetBook(
    id: id,
    title: title ?? this.title,
    workbookId: workbookId ?? this.workbookId,
    workbookTitle: workbookTitle ?? this.workbookTitle,
    cells: cells ?? this.cells,
    cellStyles: cellStyles ?? this.cellStyles,
    columnWidths: columnWidths ?? this.columnWidths,
    rowHeights: rowHeights ?? this.rowHeights,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'workbookId': parentId,
    'workbookTitle': parentTitle,
    'cells': cells,
    'cellStyles': cellStyles,
    'columnWidths': columnWidths,
    'rowHeights': rowHeights,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory SpreadsheetBook.fromJson(Map<String, dynamic> json) {
    final rawCells = json['cells'];
    final rawStyles = json['cellStyles'];
    final styles = <String, Map<String, dynamic>>{};
    if (rawStyles is Map) {
      for (final entry in rawStyles.entries) {
        if (entry.value is Map) {
          styles[entry.key.toString().toUpperCase()] =
              Map<String, dynamic>.from(entry.value as Map);
        }
      }
    }
    final id = (json['id'] ?? DateTime.now().microsecondsSinceEpoch.toString()).toString();
    final legacyTitle = (json['title'] ?? 'Untitled spreadsheet').toString();
    final hasWorkbookFields = json['workbookId'] != null;
    return SpreadsheetBook(
      id: id,
      title: (json['sheetTitle'] ?? (hasWorkbookFields ? legacyTitle : 'Sheet1')).toString(),
      workbookId: (json['workbookId'] ?? id).toString(),
      workbookTitle: (json['workbookTitle'] ?? legacyTitle).toString(),
      cells: rawCells is Map
        ? rawCells.map((key, value) => MapEntry(key.toString().toUpperCase(), value.toString()))
        : <String, String>{},
      cellStyles: styles,
      columnWidths: _readDimensionMap(json['columnWidths'], 72, 320),
      rowHeights: _readDimensionMap(json['rowHeights'], 30, 160),
      updatedAt: _readDate(json['updatedAt']),
    );
  }

  static String encodeAll(List<SpreadsheetBook> books) => jsonEncode(books.map((book) => book.toJson()).toList());

  static List<SpreadsheetBook> decodeAll(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((item) => SpreadsheetBook.fromJson(item as Map<String, dynamic>)).toList();
  }
}

Map<String, double> _readDimensionMap(
  dynamic value,
  double minimum,
  double maximum,
) {
  if (value is! Map) return const {};
  final result = <String, double>{};
  for (final entry in value.entries) {
    final number = entry.value;
    if (number is num && number.isFinite) {
      result[entry.key.toString()] =
          number.toDouble().clamp(minimum, maximum).toDouble();
    }
  }
  return result;
}

DateTime _readDate(dynamic value) {
  if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
  return DateTime.now();
}

List<String> _readTags(dynamic value) {
  if (value is List) return value.map((item) => item.toString()).toList();
  if (value is String) {
    return value.split(',').map((tag) => tag.trim()).where((tag) => tag.isNotEmpty).toList();
  }
  return const [];
}

String _legacyFolder(String folder) {
  return switch (folder.toLowerCase()) {
    'meetings' => 'Work',
    'finance' => 'Finance',
    'memos' => 'Work',
    'general' => 'Personal',
    'all' => 'Personal',
    _ => folder,
  };
}

String _legacyHtmlToText(String input) {
  if (!input.contains('<')) return input;
  return input
      .replaceAll(RegExp(r'<\s*br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</\s*(p|div|h[1-6]|li|tr)\s*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .trim();
}
