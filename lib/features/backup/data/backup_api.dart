import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../../core/logging/app_log.dart';

class BackupApi {
  BackupApi(Uri baseUri, {HttpClient? client})
    : _baseUri = baseUri,
      _client = client ?? HttpClient(),
      _ownsClient = client == null {
    if (_ownsClient) {
      _client.connectionTimeout = _requestTimeout;
    }
  }

  static const _requestTimeout = Duration(seconds: 15);

  final Uri _baseUri;
  final HttpClient _client;
  final bool _ownsClient;

  Future<BackupRemote> getBackup(String code) async {
    const operation = 'GET /v1/backup';
    final response = await _request(
      operation: operation,
      method: 'GET',
      uri: _backupUri(),
      code: code,
    );
    if (response.statusCode != HttpStatus.ok) {
      throw _httpError(operation, response);
    }

    try {
      final json = _decodeObject(response.body);
      final id = json['backupId'];
      final rawLastBackedUpAt = json['lastBackedUpAt'];
      final rawConfig = json['config'];
      final rawDays = json['days'];

      if (id is! String ||
          (rawLastBackedUpAt != null && rawLastBackedUpAt is! String) ||
          (rawConfig != null && rawConfig is! Map) ||
          rawDays is! List) {
        throw const FormatException();
      }

      final lastBackedUpAt = rawLastBackedUpAt == null
          ? null
          : _parseDateTime(rawLastBackedUpAt as String);
      final config = rawConfig == null ? null : _decodeMap(rawConfig);
      final days = rawDays.map(_decodeMap).toList(growable: false);

      return BackupRemote(
        id: id,
        lastBackedUpAt: lastBackedUpAt,
        config: config,
        days: days,
      );
    } on FormatException {
      logError('$operation HTTP ${response.statusCode} code=INVALID_RESPONSE');
      throw _invalidResponse();
    }
  }

  Future<BackupReceipt> putDay(
    String code,
    String date,
    Map<String, Object?> payload,
  ) async {
    return _put(
      operation: 'PUT /v1/backup/days/{date}',
      code: code,
      uri: _backupUri('days', date),
      payload: payload,
    );
  }

  Future<BackupReceipt> putConfig(
    String code,
    Map<String, Object?> payload,
  ) async {
    return _put(
      operation: 'PUT /v1/backup/config',
      code: code,
      uri: _backupUri('config'),
      payload: payload,
    );
  }

  Future<BackupReceipt> _put({
    required String operation,
    required String code,
    required Uri uri,
    required Map<String, Object?> payload,
  }) async {
    final int revision;
    final List<int> body;
    try {
      final rawRevision = payload['revision'];
      if (rawRevision is! int || rawRevision <= 0) {
        throw const FormatException();
      }
      revision = rawRevision;
      body = utf8.encode(jsonEncode(payload));
    } catch (error, stackTrace) {
      logError(
        '$operation code=INVALID_REQUEST',
        error: error,
        stackTrace: stackTrace,
      );
      throw const BackupApiException(
        message: 'Dữ liệu sao lưu không hợp lệ.',
        code: 'INVALID_REQUEST',
        kind: BackupApiErrorKind.data,
      );
    }

    final attempt = '$operation revision=$revision';
    final response = await _request(
      operation: attempt,
      method: 'PUT',
      uri: uri,
      code: code,
      body: body,
    );
    if (response.statusCode != HttpStatus.ok &&
        response.statusCode != HttpStatus.created) {
      throw _httpError(attempt, response);
    }

    try {
      final json = _decodeObject(response.body);
      final responseRevision = json['revision'];
      final rawBackedUpAt = json['backedUpAt'];
      if (responseRevision is! int ||
          responseRevision != revision ||
          rawBackedUpAt is! String) {
        throw const FormatException();
      }

      return BackupReceipt(
        revision: responseRevision,
        backedUpAt: _parseDateTime(rawBackedUpAt),
      );
    } on FormatException {
      logError('$attempt HTTP ${response.statusCode} code=INVALID_RESPONSE');
      throw _invalidResponse();
    }
  }

  Future<_HttpResponse> _request({
    required String operation,
    required String method,
    required Uri uri,
    required String code,
    List<int>? body,
  }) async {
    HttpClientRequest? request;
    try {
      return await _sendAndRead(
        method: method,
        uri: uri,
        code: code,
        body: body,
        onRequestOpened: (openedRequest) => request = openedRequest,
      ).timeout(_requestTimeout);
    } on TimeoutException {
      logError('$operation code=TIMEOUT');
      request?.abort();
      throw const BackupApiException(
        message: 'Máy chủ sao lưu phản hồi quá lâu. Hãy thử lại sau.',
        code: 'TIMEOUT',
        kind: BackupApiErrorKind.temporary,
      );
    } on IOException catch (error) {
      logError('$operation code=NETWORK_ERROR', error: error);
      throw const BackupApiException(
        message: 'Không thể kết nối đến máy chủ sao lưu. Hãy kiểm tra mạng và thử lại.',
        code: 'NETWORK_ERROR',
        kind: BackupApiErrorKind.temporary,
      );
    } on FormatException {
      logError('$operation code=INVALID_BACKUP_CODE');
      throw const BackupApiException(
        message: 'Không thể gửi yêu cầu sao lưu. Hãy kiểm tra mã đã nhập.',
        code: 'INVALID_BACKUP_CODE',
        kind: BackupApiErrorKind.authentication,
      );
    }
  }

  Future<_HttpResponse> _sendAndRead({
    required String method,
    required Uri uri,
    required String code,
    required void Function(HttpClientRequest request) onRequestOpened,
    List<int>? body,
  }) async {
    final request = await _client.openUrl(method, uri);
    onRequestOpened(request);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $code');
    request.headers.set(HttpHeaders.acceptHeader, ContentType.json.mimeType);
    if (body != null) {
      request.headers.contentType = ContentType(
        'application',
        'json',
        charset: 'utf-8',
      );
      request.add(body);
    }

    final response = await request.close();
    final responseBody = await response.expand((chunk) => chunk).toList();
    final retryAfter = response.headers.value(HttpHeaders.retryAfterHeader);
    return _HttpResponse(response.statusCode, responseBody, retryAfter);
  }

  Uri _backupUri([String? firstChild, String? secondChild]) {
    final basePathSegments = _baseUri.pathSegments.where(
      (segment) => segment.isNotEmpty,
    );
    final childSegments = <String>['v1', 'backup'];
    if (firstChild != null) childSegments.add(firstChild);
    if (secondChild != null) childSegments.add(secondChild);

    return _baseUri.replace(
      pathSegments: [...basePathSegments, ...childSegments],
      query: null,
      fragment: null,
    );
  }

  BackupApiException _httpError(String operation, _HttpResponse response) {
    final error = _mapHttpError(response);
    logError('$operation HTTP ${response.statusCode} code=${error.code}');
    return error;
  }

  BackupApiException _mapHttpError(_HttpResponse response) {
    final responseCode = _readErrorCode(response.body);
    final retryAfter =
        response.statusCode == HttpStatus.tooManyRequests ||
            response.statusCode == HttpStatus.serviceUnavailable
        ? _parseRetryAfter(response.retryAfter)
        : null;
    switch (response.statusCode) {
      case HttpStatus.unauthorized:
        return const BackupApiException(
          message: 'Mã sao lưu không đúng. Hãy kiểm tra lại mã đã nhập.',
          code: 'INVALID_BACKUP_CODE',
          kind: BackupApiErrorKind.authentication,
        );
      case HttpStatus.badRequest:
        return const BackupApiException(
          message: 'Yêu cầu sao lưu không hợp lệ.',
          code: 'INVALID_REQUEST',
          kind: BackupApiErrorKind.data,
        );
      case HttpStatus.conflict:
        if (responseCode == 'REVISION_PAYLOAD_MISMATCH') {
          return const BackupApiException(
            message: 'Bản sao cùng phiên bản đã có nội dung khác. Hãy kiểm tra và đồng bộ lại.',
            code: 'REVISION_PAYLOAD_MISMATCH',
            kind: BackupApiErrorKind.data,
          );
        }
        if (responseCode == 'STALE_REVISION') {
          return const BackupApiException(
            message: 'Phiên bản gửi lên cũ hơn bản sao trên máy chủ.',
            code: 'STALE_REVISION',
            kind: BackupApiErrorKind.data,
          );
        }
        return const BackupApiException(
          message: 'Dữ liệu sao lưu xung đột với phiên bản trên máy chủ.',
          code: 'BACKUP_CONFLICT',
          kind: BackupApiErrorKind.data,
        );
      case HttpStatus.unprocessableEntity:
        return const BackupApiException(
          message:
              'Dữ liệu sao lưu không hợp lệ. Hãy kiểm tra dữ liệu của mục này.',
          code: 'INVALID_BACKUP_DATA',
          kind: BackupApiErrorKind.data,
        );
      case HttpStatus.tooManyRequests:
        return BackupApiException(
          message: 'Máy chủ đang nhận quá nhiều yêu cầu. Hãy thử lại sau.',
          code: 'TOO_MANY_REQUESTS',
          kind: BackupApiErrorKind.temporary,
          retryAfter: retryAfter,
        );
      case HttpStatus.serviceUnavailable:
        return BackupApiException(
          message: 'Máy chủ sao lưu đang bận. Dữ liệu vẫn được giữ trên thiết bị; hãy thử lại sau.',
          code: 'BACKUP_UNAVAILABLE',
          kind: BackupApiErrorKind.temporary,
          retryAfter: retryAfter,
        );
      default:
        if (response.statusCode >= HttpStatus.internalServerError) {
          return const BackupApiException(
            message: 'Máy chủ sao lưu đang gặp sự cố. Dữ liệu vẫn được giữ trên thiết bị; hãy thử lại sau.',
            code: 'SERVER_UNAVAILABLE',
            kind: BackupApiErrorKind.temporary,
          );
        }
        return const BackupApiException(
          message: 'Không thể hoàn tất yêu cầu sao lưu. Hãy thử lại sau.',
          code: 'HTTP_ERROR',
          kind: BackupApiErrorKind.temporary,
        );
    }
  }

  String? _readErrorCode(List<int> body) {
    try {
      final value = jsonDecode(utf8.decode(body));
      if (value is Map && value['code'] is String) {
        final code = value['code'] as String;
        if (const {
          'REVISION_PAYLOAD_MISMATCH',
          'STALE_REVISION',
        }.contains(code)) {
          return code;
        }
      }
    } on Object {
      // The HTTP status still determines a safe error when the body is malformed.
    }
    return null;
  }

  static Duration? _parseRetryAfter(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    final seconds = int.tryParse(trimmed);
    if (seconds != null) {
      return seconds < 0 ? null : Duration(seconds: seconds);
    }

    try {
      final retryAt = HttpDate.parse(trimmed).toUtc();
      final remaining = retryAt.difference(DateTime.now().toUtc());
      return remaining.isNegative ? Duration.zero : remaining;
    } on FormatException {
      return null;
    }
  }

  static Map<String, Object?> _decodeObject(List<int> body) {
    return _decodeMap(jsonDecode(utf8.decode(body)));
  }

  static Map<String, Object?> _decodeMap(Object? value) {
    if (value is! Map) throw const FormatException();
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      if (entry.key is! String) throw const FormatException();
      result[entry.key as String] = entry.value;
    }
    return result;
  }

  static DateTime _parseDateTime(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) throw const FormatException();
    return parsed;
  }

  static BackupApiException _invalidResponse() {
    return const BackupApiException(
      message: 'Máy chủ trả về dữ liệu sao lưu không hợp lệ. Hãy thử lại sau.',
      code: 'INVALID_RESPONSE',
      kind: BackupApiErrorKind.temporary,
    );
  }

  void close() {
    if (_ownsClient) _client.close(force: true);
  }
}

class BackupRemote {
  const BackupRemote({
    required this.id,
    required this.lastBackedUpAt,
    required this.config,
    required this.days,
  });

  final String id;
  final DateTime? lastBackedUpAt;
  final Map<String, Object?>? config;
  final List<Map<String, Object?>> days;
}

class BackupReceipt {
  const BackupReceipt({required this.revision, required this.backedUpAt});

  final int revision;
  final DateTime backedUpAt;
}

enum BackupApiErrorKind { temporary, authentication, data }

class BackupApiException implements Exception {
  const BackupApiException({
    required this.message,
    required this.code,
    required this.kind,
    this.retryAfter,
  });

  final String message;
  final String code;
  final BackupApiErrorKind kind;
  final Duration? retryAfter;

  @override
  String toString() => message;
}

class _HttpResponse {
  const _HttpResponse(this.statusCode, this.body, this.retryAfter);

  final int statusCode;
  final List<int> body;
  final String? retryAfter;
}
