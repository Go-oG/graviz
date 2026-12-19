import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const url = 'https://example.com/data';

  test('解码响应后异步反序列化，再应用泛型 transform 和 idGetter', () async {
    final provider = HttpDataProvider<String>(
      url: url,
      header: const {'Accept': 'text/plain'},
      encoding: latin1,
      converter: (source) async => source.split('|'),
      transform: [FilterTransform((item) => item.isNotEmpty)],
      idGetter: (item) => item.toUpperCase(),
    );
    addTearDown(provider.dispose);

    await http.runWithClient(
      provider.init,
      () => MockClient((request) async {
        expect(request.headers['Accept'], 'text/plain');
        return http.Response.bytes(latin1.encode('café||tea'), 200);
      }),
    );
    expect(provider.value, ['café', 'tea']);
    expect(provider.buildId(provider[0]), 'CAFÉ');
  });

  test('同步转换支持类型推断，空响应跳过转换，解析错误向上传递', () async {
    final provider = HttpDataProvider(url: url, converter: (source) => [int.parse(source)]);
    addTearDown(provider.dispose);

    final List<int> rows = await provider.onConvertData('42');
    expect(rows, [42]);
    expect(await provider.onConvertData(''), isEmpty);
    await expectLater(
      http.runWithClient(provider.init, () => MockClient((_) async => http.Response('invalid', 200))),
      throwsFormatException,
    );
  });

  test('Map 快捷方法自动识别 JSON 和 CSV，支持自定义键名和分隔符', () async {
    final provider = HttpDataProvider.map(url: url, arrayItemKey: 'number', delimiter: ';');
    addTearDown(provider.dispose);
    expect(await provider.onConvertData('[1, {"number": 2}]'), [
      {'number': 1},
      {'number': 2},
    ]);
    expect(await provider.onConvertData('name;value\nA;3'), [
      {'name': 'A', 'value': 3},
    ]);
  });

  test('urlData 保留 Map 格式和默认数组键名', () async {
    final provider = urlData(url);
    addTearDown(provider.dispose);
    await http.runWithClient(provider.init, () => MockClient((_) async => http.Response('[42]', 200)));
    final Map<String, Object?> row = provider.value.single;
    expect(row, {'key': 42});
  });

  test('Map 解析使用指定的 isolate 管理器和阈值', () async {
    final manager = IsolateManager();
    addTearDown(manager.dispose);
    final provider = HttpDataProvider.map(url: url, useJson: false, isolateManager: manager, isolateThreshold: 0);
    addTearDown(provider.dispose);
    expect(await provider.onConvertData('value\n1\n'), [
      {'value': 1},
    ]);
    expect(manager.isStarted, true);
  });

  test('请求失败保留状态码且不伪装为空数据', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      request.response.statusCode = 503;
      await request.response.close();
    });
    try {
      final provider = HttpDataProvider.map(url: 'http://127.0.0.1:${server.port}');
      addTearDown(provider.dispose);
      await expectLater(
        provider.init(),
        throwsA(isA<http.ClientException>().having((e) => e.message, 'status', 'HTTP 503')),
      );
    } finally {
      await server.close(force: true);
    }
  });
  test('超时请求抛出异常并关闭连接', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {});
    try {
      final provider = HttpDataProvider.map(
        url: 'http://127.0.0.1:${server.port}',
        timeout: const Duration(milliseconds: 20),
      );
      addTearDown(provider.dispose);
      await expectLater(provider.fetchData(), throwsA(isA<TimeoutException>()));
    } finally {
      await server.close(force: true);
    }
  });
}
