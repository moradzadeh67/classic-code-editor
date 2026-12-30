/// Pure formatting of Dart VM Service value references and instances for the
/// debugger's Live Values panel.
///
/// Everything here works on decoded JSON maps (`InstanceRef` and `Instance`
/// from the VM Service protocol), never on a live VM. The output contains only
/// values and class names - no object ids or hashes - so the same data always
/// renders the same text and the panel can detect changed values by comparing
/// strings between stops.
library;

import 'dart:convert';
import 'dart:typed_data';

/// Maximum number of entries shown for a list, set or map.
const int kDartMaxEntries = 16;

/// Maximum number of characters inside a quoted Dart string (ellipsis
/// included).
const int kDartMaxStringLength = 200;

/// Text shown instead of a VM sentinel value (not initialized, optimized out).
const String kDartSentinelText = '(not set yet)';

/// Typed data kinds that behave like a list and are fetched with a bounded
/// `count`.
const Set<String> _typedDataListKinds = <String>{
  'Uint8List',
  'Uint8ClampedList',
  'Uint16List',
  'Int8List',
  'Int16List',
  'Int32List',
  'Int64List',
  'Uint32List',
  'Uint64List',
  'Float32List',
  'Float64List',
  'Float32x4List',
  'Int32x4List',
  'Float64x2List',
  'TypedData',
};

/// Returns the `name` of a VM reference map (class, function, field, ...), or
/// `null` when [ref] carries none.
String? dartRefName(Object? ref) {
  if (ref is Map && ref['name'] is String) return ref['name'] as String;
  return null;
}

/// The name to show for a VM class: core implementation classes are reported
/// with private names (`_Smi`, `_GrowableList`, `_OneByteString`, ...).
String dartTypeName(String name) => switch (name) {
  '_Smi' || '_Mint' => 'int',
  '_Double' => 'double',
  '_OneByteString' || '_TwoByteString' => 'String',
  '_GrowableList' || '_List' || '_ImmutableList' => 'List',
  '_Set' || '_ConstSet' => 'Set',
  '_Map' || '_ConstMap' => 'Map',
  _
      when name.startsWith('_') &&
          _typedDataListKinds.contains(name.substring(1)) =>
    name.substring(1),
  _ => name,
};

/// Whether [ref] is a VM `int` instance reference.
bool isDartIntRef(Map<String, dynamic> ref) {
  final name = dartRefName(ref['class']);
  return name == 'int' || name == '_Smi' || name == '_Mint';
}

/// The exact decimal text of an `int` [ref], or `null` for any other value.
String? dartIntRaw(Map<String, dynamic> ref) {
  if (!isDartIntRef(ref)) return null;
  final value = ref['valueAsString'];
  return value is String ? value : null;
}

/// Whether [ref] is a VM sentinel (not initialized, optimized out, ...).
bool isDartSentinel(Map<String, dynamic> ref) {
  final type = ref['type'];
  return type == 'Sentinel' ||
      type == '@Sentinel' ||
      _kindOf(ref) == 'Sentinel';
}

/// Whether [ref] is a string instance reference.
bool isDartStringRef(Map<String, dynamic> ref) {
  if (_kindOf(ref) == 'String') return true;
  return dartRefName(ref['class']) == 'String' &&
      ref['valueAsString'] is String;
}

/// Whether [ref] is a list, set, map or typed data list whose content lives
/// behind an object id.
bool isDartCollectionRef(Map<String, dynamic> ref) {
  final kind = _kindOf(ref);
  if (kind == 'List' || kind == 'Set' || kind == 'Map') return true;
  if (_typedDataListKinds.contains(kind)) return true;
  if (kind.isEmpty) {
    final name = dartRefName(ref['class']);
    return name == 'List' || name == 'Set' || name == 'Map';
  }
  return false;
}

/// Whether the debugger must call `getObject` for [ref] to render its content.
bool needsDartObjectFetch(Map<String, dynamic> ref) {
  if (isDartSentinel(ref)) return false;
  final id = ref['id'];
  if (id is! String || id.isEmpty) return false;
  return isDartCollectionRef(ref) || _kindOf(ref) == 'PlainInstance';
}

/// Formats an [InstanceRef] when its content has not been fetched: strings are
/// quoted and truncated, sentinels become [kDartSentinelText], collections and
/// plain objects show their class name, and numbers, bools and null keep their
/// VM text.
String formatDartRef(Map<String, dynamic> ref) {
  if (isDartSentinel(ref)) return kDartSentinelText;
  if (isDartStringRef(ref)) return formatDartStringRef(ref);
  final kind = _kindOf(ref);
  if (kind == 'Null') return 'null';
  if (isDartCollectionRef(ref) || kind == 'PlainInstance') {
    return _classOrKindLabel(ref);
  }
  final valueAsString = ref['valueAsString'];
  if (valueAsString is String) return valueAsString;
  return _classOrKindLabel(ref);
}

/// Formats a string [InstanceRef] as `"..."`, capped at
/// [kDartMaxStringLength] characters including the trailing `...`.
String formatDartStringRef(Map<String, dynamic> ref) {
  final raw = ref['valueAsString'];
  final truncated = ref['valueAsStringIsTruncated'] == true;
  return '"${_stringBody(raw is String ? raw : '', truncated: truncated)}"';
}

/// Formats a fetched `Instance` (the answer of `getObject`) for the top level
/// of a variable: lists/sets/maps with at most [kDartMaxEntries] entries, and
/// plain objects as `ClassName {field: value}` one level deep.
///
/// Returns `null` when [object] is missing or not a kind this formatter knows,
/// so the caller keeps the class name it already had.
String? formatDartObject(
  Map<String, dynamic>? object, {
  String? fallbackClassName,
}) {
  if (object == null) return null;
  final kind = _kindOf(object);
  if (kind == 'List' ||
      kind == 'TypedData' ||
      _typedDataListKinds.contains(kind)) {
    return object['bytes'] is String
        ? _formatTypedData(object, kind)
        : _formatSequence(object, '[', ']', 'elements');
  }
  if (kind == 'Set') return _formatSequence(object, '{', '}', 'elements');
  if (kind == 'Map') return _formatMap(object);
  if (kind == 'PlainInstance') {
    return _formatPlainInstance(object, fallbackClassName);
  }
  if (kind.isEmpty) {
    final name = dartRefName(object['class']) ?? fallbackClassName;
    if (name == 'List') return _formatSequence(object, '[', ']', 'elements');
    if (name == 'Set') return _formatSequence(object, '{', '}', 'elements');
    if (name == 'Map') return _formatMap(object);
  }
  return null;
}

String _kindOf(Map<String, dynamic> ref) {
  final kind = ref['kind'];
  return kind is String ? kind : '';
}

String _classOrKindLabel(Map<String, dynamic> ref) {
  final name = dartRefName(ref['class']);
  if (name != null && name.isNotEmpty) return dartTypeName(name);
  final kind = _kindOf(ref);
  if (kind.isNotEmpty) return kind;
  return '…';
}

String _stringBody(String raw, {bool truncated = false}) {
  var text = raw;
  var cut = truncated;
  if (text.length > kDartMaxStringLength) {
    text = text.substring(0, kDartMaxStringLength);
    cut = true;
  }
  if (cut) {
    if (text.length > kDartMaxStringLength - 3) {
      text = text.substring(0, kDartMaxStringLength - 3);
    }
    return '$text...';
  }
  return text;
}

/// Formats a value nested one level inside a collection or object. Nested
/// collections and objects collapse to their class name.
String _formatInnerRef(Object? raw) {
  if (raw is! Map<String, dynamic>) return raw?.toString() ?? 'null';
  if (isDartSentinel(raw)) return kDartSentinelText;
  if (isDartStringRef(raw)) return formatDartStringRef(raw);
  final kind = _kindOf(raw);
  if (isDartCollectionRef(raw) || kind == 'PlainInstance') {
    return _classOrKindLabel(raw);
  }
  return formatDartRef(raw);
}

String _formatSequence(
  Map<String, dynamic> object,
  String open,
  String close,
  String field,
) {
  final rawList = object[field];
  final items = <String>[];
  if (rawList is List) {
    final limit = rawList.length < kDartMaxEntries
        ? rawList.length
        : kDartMaxEntries;
    for (var i = 0; i < limit; i++) {
      items.add(_formatInnerRef(rawList[i]));
    }
  }
  final length = object['length'];
  final total = length is int
      ? length
      : (rawList is List ? rawList.length : items.length);
  if (total > items.length || total > kDartMaxEntries) items.add('...');
  return '$open${items.join(', ')}$close';
}

/// The VM sends the content of a typed data list as base64 `bytes` in host
/// (little-endian) order, not as `elements`. Returns `null` for the SIMD
/// kinds, which keep their class name.
String? _formatTypedData(Map<String, dynamic> object, String kind) {
  final int size;
  final Object Function(ByteData data, int offset) read;
  switch (kind) {
    case 'Uint8List' || 'Uint8ClampedList':
      size = 1;
      read = (data, offset) => data.getUint8(offset);
    case 'Int8List':
      size = 1;
      read = (data, offset) => data.getInt8(offset);
    case 'Uint16List':
      size = 2;
      read = (data, offset) => data.getUint16(offset, Endian.little);
    case 'Int16List':
      size = 2;
      read = (data, offset) => data.getInt16(offset, Endian.little);
    case 'Uint32List':
      size = 4;
      read = (data, offset) => data.getUint32(offset, Endian.little);
    case 'Int32List':
      size = 4;
      read = (data, offset) => data.getInt32(offset, Endian.little);
    case 'Uint64List':
      size = 8;
      read = (data, offset) =>
          BigInt.from(data.getInt64(offset, Endian.little)).toUnsigned(64);
    case 'Int64List':
      size = 8;
      read = (data, offset) => data.getInt64(offset, Endian.little);
    case 'Float32List':
      size = 4;
      read = (data, offset) => data.getFloat32(offset, Endian.little);
    case 'Float64List':
      size = 8;
      read = (data, offset) => data.getFloat64(offset, Endian.little);
    default:
      return null;
  }
  final bytes = base64Decode(object['bytes'] as String);
  final data = ByteData.sublistView(bytes);
  final available = bytes.length ~/ size;
  final length = object['length'];
  final total = length is int ? length : available;
  final shown = available < kDartMaxEntries ? available : kDartMaxEntries;
  final items = <String>[
    for (var i = 0; i < shown; i++) '${read(data, i * size)}',
    if (total > shown) '...',
  ];
  return '[${items.join(', ')}]';
}

String _formatMap(Map<String, dynamic> object) {
  final entries = <String>[];
  final raw = object['associations'];
  if (raw is List) {
    final limit = raw.length < kDartMaxEntries ? raw.length : kDartMaxEntries;
    for (var i = 0; i < limit; i++) {
      final association = raw[i];
      if (association is! Map<String, dynamic>) continue;
      final key = _formatMapKey(association['key']);
      final value = _formatInnerRef(association['value']);
      entries.add('$key: $value');
    }
  }
  final length = object['length'];
  final total = length is int
      ? length
      : (raw is List ? raw.length : entries.length);
  if (total > entries.length || total > kDartMaxEntries) entries.add('...');
  return '{${entries.join(', ')}}';
}

String _formatMapKey(Object? raw) {
  if (raw is! Map<String, dynamic>) return raw?.toString() ?? 'null';
  if (isDartSentinel(raw)) return kDartSentinelText;
  if (isDartStringRef(raw)) {
    // Map keys are shown without quotes, e.g. `{a: 1}`.
    final value = raw['valueAsString'];
    return _stringBody(
      value is String ? value : '',
      truncated: raw['valueAsStringIsTruncated'] == true,
    );
  }
  return _formatInnerRef(raw);
}

String _formatPlainInstance(
  Map<String, dynamic> object,
  String? fallbackClassName,
) {
  final className = dartTypeName(
    dartRefName(object['class']) ??
        (fallbackClassName != null && fallbackClassName.isNotEmpty
            ? fallbackClassName
            : 'Object'),
  );
  final fields = object['fields'];
  final parts = <String>[];
  if (fields is List) {
    for (final field in fields) {
      if (field is! Map<String, dynamic>) continue;
      final declName = dartRefName(field['decl']);
      final rawName = field['name'];
      final name = declName ?? (rawName is String ? rawName : null);
      if (name == null) continue;
      parts.add('$name: ${_formatInnerRef(field['value'])}');
    }
  }
  return '$className {${parts.join(', ')}}';
}
