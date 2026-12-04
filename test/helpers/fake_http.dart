import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// What a [FakeApi] route answers.
final class FakeReply {
  const FakeReply(this.status, [this.body]);

  /// RFC 9457 Problem Details, as the API sends errors.
  FakeReply.problem(this.status, String code, {String? detail})
    : body = {
        'type': 'about:blank',
        'status': status,
        'code': code,
        'detail': ?detail,
      };

  final int status;
  final Object? body;
}

typedef FakeRoute = FutureOr<FakeReply> Function(RequestOptions request);

/// In-memory HTTP transport for Dio: routes by method + the path passed to
/// Dio (e.g. `GET /devices`), records every request. Unrouted calls get 404.
class FakeApi implements HttpClientAdapter {
  final _routes = <String, FakeRoute>{};
  final requests = <RequestOptions>[];

  void on(String method, String path, FakeRoute route) =>
      _routes['$method $path'] = route;

  /// Requests sent to [path] (any method).
  List<RequestOptions> sentTo(String path) => [
    for (final r in requests)
      if (r.path == path) r,
  ];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final route = _routes['${options.method} ${options.path}'];
    final reply = route == null
        ? FakeReply.problem(404, 'no_route')
        : await route(options);
    final body = reply.body;
    if (body == null) return ResponseBody.fromString('', reply.status);
    return ResponseBody.fromString(
      jsonEncode(body),
      reply.status,
      headers: {
        Headers.contentTypeHeader: [
          reply.status >= 400
              ? 'application/problem+json'
              : Headers.jsonContentType,
        ],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// A transport failure (no connection), as Dio reports it.
Never offline(RequestOptions request) => throw DioException(
  requestOptions: request,
  type: DioExceptionType.connectionError,
);
