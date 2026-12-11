import 'dart:convert';

import 'package:dio/dio.dart';

/// Builds a copy-pasteable cURL command from HTTP-ish call data.
///
/// Never throws on non-JSON bodies (e.g. Dio [FormData]); those use a safe
/// placeholder instead of [jsonEncode].
String buildCurl({
  required String method,
  required String url,
  Map<String, dynamic>? headers,
  Object? body,
}) {
  try {
    final buffer =
        StringBuffer("curl -X ${method.toUpperCase()} '${_escape(url)}'");

    headers?.forEach((key, value) {
      if (value == null) return;
      final lower = key.toLowerCase();
      if (lower == 'content-length') return;
      buffer.write(" \\\n  -H '${_escape('$key: $value')}'");
    });

    final payload = _encodeBody(body);
    if (payload != null) {
      buffer.write(" \\\n  --data '${_escape(payload)}'");
    }

    return buffer.toString();
  } catch (_) {
    return "curl -X ${method.toUpperCase()} '${_escape(url)}' "
        "# [body omitted: serialization failed]";
  }
}

String? _encodeBody(Object? body) {
  if (body == null) return null;
  if (body is String) return body;
  if (body is FormData) return _formDataPlaceholder(body);
  if (_isJsonSafe(body)) {
    try {
      return jsonEncode(body);
    } catch (_) {
      return body.toString();
    }
  }
  return body.toString();
}

/// True for values [jsonEncode] can serialize without custom converters.
bool _isJsonSafe(Object? value) {
  if (value == null || value is num || value is bool || value is String) {
    return true;
  }
  if (value is Map) {
    return value.values.every(_isJsonSafe);
  }
  if (value is List) {
    return value.every(_isJsonSafe);
  }
  return false;
}

String _formDataPlaceholder(FormData formData) {
  final parts = <String>[];
  for (final field in formData.fields) {
    parts.add('${field.key}=${field.value}');
  }
  for (final file in formData.files) {
    final name = file.value.filename ?? 'file';
    parts.add('${file.key}=[file:$name]');
  }
  if (parts.isEmpty) return '[multipart FormData]';
  return '[multipart FormData: ${parts.join(', ')}]';
}

String _escape(String input) => input.replaceAll("'", r"'\''");
