Map<String, dynamic> asMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return {};
}

dynamic firstFilledList(List<dynamic> values) {
  for (final value in values) {
    if (value is List && value.isNotEmpty) return value;
  }
  for (final value in values) {
    if (value != null) return value;
  }
  return const [];
}

List<Map<String, dynamic>> mapList(dynamic value) {
  if (value is List) {
    return [
      for (final item in value)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }
  if (value is Map) {
    final map = Map<String, dynamic>.from(value);
    for (final key in [
      'rows',
      'items',
      'results',
      'records',
      'data',
      'entries',
      'serviceEntries',
      'products',
      'consumables',
      'deviceModels',
      'models',
      'criteria',
      'qcCriteria',
      'checks',
      'requests',
      'spareRequests',
      'complaintRequests',
      'customFields',
    ]) {
      if (map[key] is List) return mapList(map[key]);
    }
  }
  return [];
}

String pick(Map<String, dynamic> json, List<String> keys,
    [String fallback = '']) {
  for (final key in keys) {
    if (!json.containsKey(key) || json[key] == null) continue;
    final value = json[key];
    if (value is Map) {
      final nested = pick(asMap(value),
          const ['name', 'label', 'fullName', 'value', 'code'], '');
      if (nested.isNotEmpty) return nested;
      continue;
    }
    final text = value.toString().trim();
    if (text.isNotEmpty && text != 'null') return text;
  }
  return fallback;
}

double numOf(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('${value ?? ''}') ?? 0;
}

int intOf(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse('${value ?? ''}') ?? 0;
}

bool boolOf(dynamic value) {
  if (value is bool) return value;
  final text = '${value ?? ''}'.toLowerCase();
  return text == 'true' || text == '1' || text == 'yes';
}

DateTime dateOf(dynamic value) => dateOrNull(value) ?? DateTime.now();

DateTime? dateOrNull(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}

List<String> stringList(dynamic value) {
  if (value is List) {
    return [
      for (final item in value)
        if (item is Map)
          pick(asMap(item), const [
            'deviceLabel',
            'name',
            'label',
            'text',
            'title',
          ])
        else if ('$item'.trim().isNotEmpty)
          '$item'.trim(),
    ].where((item) => item.isNotEmpty).toList();
  }
  return [];
}
