import 'dart:async';
import 'dart:convert';

import 'package:fitness_tracker_app/services/timeout_client.dart';
import 'package:fitness_tracker_app/utils/friendly_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Answers after [delay] with [body], or never when [delay] is null. With
/// [stall], the body sends its first part and then nothing more.
class _SlowClient extends http.BaseClient {
  _SlowClient({this.delay, this.body = 'ok', this.stall = false});

  final Duration? delay;
  final String body;
  final bool stall;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (delay == null) return Completer<http.StreamedResponse>().future;
    await Future<void>.delayed(delay!);
    final controller = StreamController<List<int>>();
    controller.add(utf8.encode(body));
    if (!stall) controller.close();
    return http.StreamedResponse(controller.stream, 200, request: request);
  }
}

void main() {
  final url = Uri.parse('https://api.example.test/profile');

  test('an ordinary answer comes through unchanged', () async {
    final client = TimeoutClient(_SlowClient(delay: Duration.zero, body: '{"name":"Me"}'));

    final response = await client.get(url);

    expect(response.statusCode, 200);
    expect(response.body, '{"name":"Me"}');
  });

  test('a server that never answers ends in a timeout', () async {
    final client = TimeoutClient(_SlowClient(), responseTimeout: const Duration(milliseconds: 20));

    await expectLater(client.get(url), throwsA(isA<TimeoutException>()));
  });

  test('a timeout reads as a connection problem', () {
    expect(friendlyError(TimeoutException('No response')), contains('internet connection'));
  });

  test('an upload gets longer than an ordinary request', () async {
    final client = TimeoutClient(
      _SlowClient(delay: const Duration(milliseconds: 60)),
      responseTimeout: const Duration(milliseconds: 20),
      uploadTimeout: const Duration(seconds: 5),
    );

    await expectLater(client.get(url), throwsA(isA<TimeoutException>()));

    final upload = http.MultipartRequest('POST', url)..fields['a'] = 'b';
    final response = await client.send(upload);
    expect(response.statusCode, 200);
  });

  test('a body that stops arriving ends in a timeout', () async {
    final client = TimeoutClient(
      _SlowClient(delay: Duration.zero, stall: true),
      idleTimeout: const Duration(milliseconds: 20),
    );

    await expectLater(client.get(url), throwsA(isA<TimeoutException>()));
  });
}
