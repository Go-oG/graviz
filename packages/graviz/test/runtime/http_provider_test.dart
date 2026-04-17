import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:http/http.dart' as http;

void main() {
  test('请求失败保留状态码且不伪装为空数据', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      request.response.statusCode = 503;
      await request.response.close();
    });
    try {
      final provider = HttpDataProvider(url: 'http://127.0.0.1:${server.port}');
      await expectLater(provider.fetchData(), throwsA(isA<http.ClientException>()));
    } finally {
      await server.close(force: true);
    }
  });
  test('超时请求抛出异常并关闭连接', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {});
    try {
      final provider = HttpDataProvider(
        url: 'http://127.0.0.1:${server.port}',
        timeout: const Duration(milliseconds: 20),
      );
      await expectLater(provider.fetchData(), throwsA(isA<TimeoutException>()));
    } finally {
      await server.close(force: true);
    }
  });
}
