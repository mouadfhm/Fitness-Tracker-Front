import 'dart:async';

import 'package:http/http.dart' as http;

/// Puts a time limit on every request, so a server that stops answering
/// shows the "check your connection" message instead of a spinner that never
/// ends. `main` installs it around `LocaleHeaderClient` with
/// `http.runWithClient`, which covers every top-level `http.get`/`post`/...
/// call and `MultipartRequest.send`.
///
/// [TimeoutException] is what `friendlyError` turns into that message.
class TimeoutClient extends http.BaseClient {
  TimeoutClient(
    this._inner, {
    this.responseTimeout = const Duration(seconds: 30),
    this.uploadTimeout = const Duration(seconds: 90),
    this.idleTimeout = const Duration(seconds: 30),
  });

  final http.Client _inner;

  /// Until the response starts (headers), for an ordinary request.
  final Duration responseTimeout;

  /// The same for an upload (a photo), which takes longer to send.
  final Duration uploadTimeout;

  /// The longest wait for the next part of a response body once it has
  /// started. A long download (the food list) is fine as long as it moves.
  final Duration idleTimeout;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final limit = request is http.MultipartRequest ? uploadTimeout : responseTimeout;
    final response = await _inner.send(request).timeout(
          limit,
          onTimeout: () => throw TimeoutException('No response from ${request.url.host}', limit),
        );

    final body = response.stream.timeout(
      idleTimeout,
      onTimeout: (sink) {
        sink.addError(TimeoutException('The response from ${request.url.host} stopped', idleTimeout));
        sink.close();
      },
    );

    return http.StreamedResponse(
      body,
      response.statusCode,
      contentLength: response.contentLength,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  /// Closing the client also drops a request still waiting after its time
  /// ran out.
  @override
  void close() => _inner.close();
}
