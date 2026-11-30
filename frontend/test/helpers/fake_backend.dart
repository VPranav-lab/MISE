import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// A recorded request, as seen by the fake backend.
class FakeRequest {
  FakeRequest(this.method, this.path, this.headers, this.body);

  final String method;
  final String path;
  final Map<String, dynamic> headers;
  final Object? body;

  String? get authorization => headers['Authorization'] as String?;
}

/// What the fake backend answers: an HTTP status and a JSON body.
typedef FakeReply = (int status, Object? json);

/// Replaces Dio's network layer in tests. [handler] decides the reply for
/// each request; every request is recorded in [requests].
class FakeBackend implements HttpClientAdapter {
  FakeBackend(this.handler);

  FutureOr<FakeReply> Function(FakeRequest request) handler;
  final requests = <FakeRequest>[];

  /// When true, every request fails as if the device were offline.
  bool offline = false;

  static Map<String, dynamic> ok(Object? data) => {
    'success': true,
    'message': 'OK',
    'data': data,
  };

  static Map<String, dynamic> fail(String code, {Object? details}) => {
    'success': false,
    'message': code,
    'error': {'code': code, 'details': ?details},
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    final request = FakeRequest(
      options.method,
      options.path,
      options.headers,
      options.data,
    );
    requests.add(request);
    final (status, json) = await handler(request);
    return ResponseBody.fromString(
      json is String ? json : jsonEncode(json),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
