/// `ANA-003` — CUSTOM REPORT DEFINITIONS, CLIENT SIDE.
/// =================================================================================================
///
/// READERS of the `api/admin/analytics-custom-reports` payload. A definition is METADATA — one
/// grouping, one-to-five measures, an optional order-state filter and a name — so these classes hold
/// no figure and no money: the `GET` lists the store's saved definitions plus the CLOSED vocabulary
/// a builder needs, and the `POST`/`DELETE` echo the one row they changed. EVERYTHING FAILS CLOSED: a
/// non-map row is dropped, a missing list yields an empty collection, an unknown key is simply absent.
class CustomReportDefinition {
  final String name;
  final String dimension;

  /// The measure keys, in the server's canonical order (never the order they were chosen in).
  final List<String> measures;

  /// The order-state filter, or null for "every order whatever its state".
  final int? orderState;

  const CustomReportDefinition({
    required this.name,
    required this.dimension,
    required this.measures,
    required this.orderState,
  });

  factory CustomReportDefinition.fromJson(Map<String, dynamic> json) {
    final rawMeasures = json['measures'];
    return CustomReportDefinition(
      name: (json['name'] ?? '').toString(),
      dimension: (json['dimension'] ?? '').toString(),
      measures: rawMeasures is List
          ? rawMeasures.map((m) => m.toString()).where((m) => m.isNotEmpty).toList()
          : <String>[],
      orderState: _nullableInt(json['order_state']),
    );
  }

  /// The body the save door reads. `order_state` is omitted when null, because the server's
  /// tri-state treats a present `0` as the real "Pending" state and absence as "no filter".
  Map<String, dynamic> toBody() => <String, dynamic>{
        'name': name,
        'dimension': dimension,
        'measures': measures,
        if (orderState != null) 'order_state': orderState,
      };
}

/// One `{key, label, definition}` entry of the closed vocabulary. A grouping or a measure; order
/// states carry no definition sentence, so [definition] is empty for them.
class CustomReportVocabularyEntry {
  final String key;
  final String label;
  final String definition;

  const CustomReportVocabularyEntry({
    required this.key,
    required this.label,
    required this.definition,
  });

  factory CustomReportVocabularyEntry.fromJson(Map<String, dynamic> json) {
    return CustomReportVocabularyEntry(
      key: (json['key'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      definition: (json['definition'] ?? '').toString(),
    );
  }
}

/// An order-state option — a numeric key and its label. Kept apart from the `{key,label,definition}`
/// entries because its key is an int, not a string.
class CustomReportOrderState {
  final int key;
  final String label;

  const CustomReportOrderState({required this.key, required this.label});

  factory CustomReportOrderState.fromJson(Map<String, dynamic> json) {
    return CustomReportOrderState(
      key: _int(json['key']),
      label: (json['label'] ?? '').toString(),
    );
  }
}

/// The whole `GET` payload: the store's saved definitions and the vocabulary to build another.
class CustomReportLibrary {
  final List<CustomReportDefinition> reports;
  final List<CustomReportVocabularyEntry> dimensions;
  final List<CustomReportVocabularyEntry> measures;
  final List<CustomReportOrderState> orderStates;
  final String populationNote;
  final int maxReports;
  final int maxMeasures;

  /// True once a readable payload was parsed (distinct from a store with no reports yet).
  final bool readable;

  const CustomReportLibrary({
    required this.reports,
    required this.dimensions,
    required this.measures,
    required this.orderStates,
    required this.populationNote,
    required this.maxReports,
    required this.maxMeasures,
    required this.readable,
  });

  static const CustomReportLibrary empty = CustomReportLibrary(
    reports: <CustomReportDefinition>[],
    dimensions: <CustomReportVocabularyEntry>[],
    measures: <CustomReportVocabularyEntry>[],
    orderStates: <CustomReportOrderState>[],
    populationNote: '',
    maxReports: 0,
    maxMeasures: 5,
    readable: false,
  );

  bool get atCap => reports.length >= maxReports && maxReports > 0;

  factory CustomReportLibrary.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return empty;
    }

    final reportRows = data['reports'];
    final vocab = data['vocabulary'];
    final Map<String, dynamic> vocabulary =
        vocab is Map ? Map<String, dynamic>.from(vocab) : <String, dynamic>{};
    final limits = data['limits'];
    final Map<String, dynamic> lim =
        limits is Map ? Map<String, dynamic>.from(limits) : <String, dynamic>{};

    return CustomReportLibrary(
      reports: reportRows is List
          ? reportRows
              .whereType<Map>()
              .map((m) => CustomReportDefinition.fromJson(Map<String, dynamic>.from(m)))
              .where((d) => d.name.isNotEmpty)
              .toList()
          : <CustomReportDefinition>[],
      dimensions: _entries(vocabulary['dimensions']),
      measures: _entries(vocabulary['measures']),
      orderStates: vocabulary['order_states'] is List
          ? (vocabulary['order_states'] as List)
              .whereType<Map>()
              .map((m) => CustomReportOrderState.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : <CustomReportOrderState>[],
      populationNote: (vocabulary['population_note'] ?? '').toString(),
      maxReports: _int(lim['max_reports']),
      maxMeasures: _int(lim['max_measures']) == 0 ? 5 : _int(lim['max_measures']),
      readable: true,
    );
  }

  static List<CustomReportVocabularyEntry> _entries(dynamic rows) {
    if (rows is! List) {
      return <CustomReportVocabularyEntry>[];
    }
    return rows
        .whereType<Map>()
        .map((m) => CustomReportVocabularyEntry.fromJson(Map<String, dynamic>.from(m)))
        .where((e) => e.key.isNotEmpty)
        .toList();
  }
}

/// The outcome of a save or delete. The door answers HTTP 200 for both success and refusal (never a
/// 401), so the client branches on [ok] and, on a bad save, [field] — the machine key naming which
/// input to fix: `name`, `dimension` or `measures`.
class CustomReportWriteResult {
  final bool ok;
  final String message;

  /// Machine outcome: invalid_definition / too_many_reports / not_found / not_authorised / no_store.
  final String outcome;

  /// For a bad save only: which field to highlight. Empty otherwise.
  final String field;

  const CustomReportWriteResult({
    required this.ok,
    required this.message,
    required this.outcome,
    required this.field,
  });

  factory CustomReportWriteResult.fromResponse(Map<String, dynamic> response) {
    final ok = response['status'].toString() == '1';
    final data = response['data'];
    final Map<String, dynamic> d =
        data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
    return CustomReportWriteResult(
      ok: ok,
      message: (response['message'] ?? '').toString(),
      outcome: (d['outcome'] ?? '').toString(),
      field: (d['field'] ?? '').toString(),
    );
  }

  static const CustomReportWriteResult offline = CustomReportWriteResult(
    ok: false,
    message: '',
    outcome: 'offline',
    field: '',
  );
}

/// A column of a run result: the measure key, its label, whether it is money, and the sentence that
/// says what its foot MEANS (not always "the column added up").
class CustomReportColumn {
  final String key;
  final String label;
  final bool isMoney;
  final String totalMeaning;

  const CustomReportColumn({
    required this.key,
    required this.label,
    required this.isMoney,
    required this.totalMeaning,
  });

  factory CustomReportColumn.fromJson(Map<String, dynamic> json) {
    return CustomReportColumn(
      key: (json['key'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      isMoney: json['is_money'] == true,
      totalMeaning: (json['total_meaning'] ?? '').toString(),
    );
  }
}

/// One row of a run result. `values` maps a measure key to its DISPLAY value — a composed string for
/// a money measure, an integer for a count, null for "could not be read". `partial` flags a bucket
/// (a part-month at either end of the window) that is only partly inside the period.
class CustomReportRow {
  final String key;
  final String label;
  final bool partial;
  final Map<String, dynamic> values;

  const CustomReportRow({
    required this.key,
    required this.label,
    required this.partial,
    required this.values,
  });

  factory CustomReportRow.fromJson(Map<String, dynamic> json) {
    final v = json['values'];
    return CustomReportRow(
      key: (json['key'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      partial: json['partial'] == true,
      values: v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{},
    );
  }

  /// The display text for a measure — money strings and counts arrive ready to show; a null reads
  /// as a dash so a merchant is never shown a confident zero for a figure that could not be read.
  String display(String measureKey) {
    final raw = values[measureKey];
    if (raw == null) {
      return '—';
    }
    return raw.toString();
  }
}

/// The whole run payload: the definition echoed, the columns, the rows, the totals, the currency,
/// and the caveats/notes already worded for the merchant by the server.
class CustomReportResult {
  final CustomReportDefinition report;
  final List<CustomReportColumn> columns;
  final List<CustomReportRow> rows;
  final Map<String, dynamic> totals;
  final String currency;
  final List<String> caveats;
  final List<String> notes;
  final String populationNote;

  /// True once a readable payload was parsed; a refusal (status 0) leaves this false with [error] set.
  final bool readable;
  final String error;

  const CustomReportResult({
    required this.report,
    required this.columns,
    required this.rows,
    required this.totals,
    required this.currency,
    required this.caveats,
    required this.notes,
    required this.populationNote,
    required this.readable,
    required this.error,
  });

  static CustomReportResult failed(String message) => CustomReportResult(
        report: const CustomReportDefinition(name: '', dimension: '', measures: <String>[], orderState: null),
        columns: <CustomReportColumn>[],
        rows: <CustomReportRow>[],
        totals: <String, dynamic>{},
        currency: '',
        caveats: <String>[],
        notes: <String>[],
        populationNote: '',
        readable: false,
        error: message,
      );

  String totalDisplay(String measureKey) {
    final raw = totals[measureKey];
    return raw == null ? '—' : raw.toString();
  }

  factory CustomReportResult.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return failed('');
    }

    final reportMap = data['report'];
    final cols = data['columns'];
    final rowList = data['rows'];
    final tot = data['totals'];

    return CustomReportResult(
      report: reportMap is Map
          ? CustomReportDefinition.fromJson(Map<String, dynamic>.from(reportMap))
          : const CustomReportDefinition(name: '', dimension: '', measures: <String>[], orderState: null),
      columns: cols is List
          ? cols
              .whereType<Map>()
              .map((m) => CustomReportColumn.fromJson(Map<String, dynamic>.from(m)))
              .where((c) => c.key.isNotEmpty)
              .toList()
          : <CustomReportColumn>[],
      rows: rowList is List
          ? rowList
              .whereType<Map>()
              .map((m) => CustomReportRow.fromJson(Map<String, dynamic>.from(m)))
              .toList()
          : <CustomReportRow>[],
      totals: tot is Map ? Map<String, dynamic>.from(tot) : <String, dynamic>{},
      currency: (data['currency'] ?? '').toString(),
      caveats: _stringList(data['caveats']),
      notes: _stringList(data['notes']),
      populationNote: (data['population_note'] ?? '').toString(),
      readable: true,
      error: '',
    );
  }

  static List<String> _stringList(dynamic rows) {
    if (rows is! List) {
      return <String>[];
    }
    return rows.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
  }
}

int _int(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

int? _nullableInt(dynamic value) {
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value.toString());
}
