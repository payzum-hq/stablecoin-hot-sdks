import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:stablecoin_hot_submit/stablecoin_hot_submit.dart';

/// One-shot local server; returns its base URL and the raw request it saw.
Future<(String, Future<String>)> startServer(int status, String body) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final requestCompleter = Completer<String>();
  server.listen((req) async {
    final raw = await utf8.decoder.bind(req).join();
    requestCompleter.complete('${req.headers.value('authorization')}\n$raw');
    req.response.statusCode = status;
    req.response.headers.contentType = ContentType.json;
    req.response.write(body);
    await req.response.close();
    await server.close(force: true);
  });
  return ('http://127.0.0.1:${server.port}', requestCompleter.future);
}

Matcher failsWith(String code, {int? status}) {
  var matcher = isA<StablecoinHotException>().having((e) => e.code, 'code', code);
  if (status != null) matcher = matcher.having((e) => e.status, 'status', status);
  return throwsA(matcher);
}

void main() {
  test('submits with bearer token', () async {
    final (baseUrl, request) = await startServer(
      200,
      '{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}',
    );
    final client = SubmitClient('sh_dir_test', baseUrl: '$baseUrl/');
    final result = await client.submit({
      'name': 'Acme',
      'tagline': 'Pay bills with USDC.',
      'website': 'https://acme.test',
      'categories': ['payments'],
      'contact_email': 'a@acme.test',
    });
    expect(result.redirect, '/directory/submit/thanks/');
    expect(result.submissionId, 'sub_1');
    final seen = await request;
    expect(seen, contains('Bearer sh_dir_test'));
    expect(seen, contains('"name":"Acme"'));
  });

  test('maps rate limit errors', () async {
    final (baseUrl, _) = await startServer(429, '{"error":"rate_limited"}');
    final client = SubmitClient('sh_dir_test', baseUrl: baseUrl);
    await expectLater(client.submit({'name': 'Acme'}), failsWith('rate_limited', status: 429));
  });

  test('exposes validation issues', () async {
    final (baseUrl, _) = await startServer(400, '{"error":"invalid_payload","issues":[{"path":["website"]}]}');
    final client = SubmitClient('sh_dir_test', baseUrl: baseUrl);
    await expectLater(
      client.submit({'name': 'Acme'}),
      throwsA(isA<StablecoinHotException>().having((e) => e.issues.length, 'issues', 1)),
    );
  });

  test('rejects malformed success bodies', () async {
    final (baseUrl, _) = await startServer(200, '<html>oops</html>');
    await expectLater(
      SubmitClient('t', baseUrl: baseUrl).submit({'name': 'A'}),
      failsWith('invalid_response', status: 200),
    );
  });

  test('maps connection failures', () async {
    await expectLater(
      SubmitClient('t', baseUrl: 'http://127.0.0.1:1').submit({'name': 'A'}),
      failsWith('network_error', status: 0),
    );
  });

  test('rejects non-serializable payloads', () async {
    await expectLater(
      SubmitClient('t').submit({'name': DateTime(2026)}),
      failsWith('invalid_payload'),
    );
  });

  test('validates constructor arguments', () {
    expect(() => SubmitClient('  '), failsWith('missing_token'));
    expect(() => SubmitClient('t', timeout: Duration.zero), failsWith('invalid_argument'));
    expect(() => SubmitClient('t', baseUrl: 'not a url'), failsWith('invalid_argument'));
  });
}
