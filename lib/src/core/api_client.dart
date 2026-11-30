import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef J = Map<String, dynamic>;

/// Error surfaced to screens. [message] is user-readable.
class ApiError implements Exception {
  ApiError(this.status, this.message, [this.fieldErrors = const {}]);
  final int status;
  final String message;
  final Map<String, List<String>> fieldErrors;

  bool get isNetwork => status == 0;

  factory ApiError.fromDio(DioException e) {
    final status = e.response?.statusCode ?? 0;
    final data = e.response?.data;
    if (status == 0) {
      assert(() {
        // ignore: avoid_print
        print('API network error: ${e.type} ${e.requestOptions.uri} -> ${e.error}');
        return true;
      }());
      return ApiError(0, 'No connection. Check your internet and try again.');
    }
    String? msg;
    final fields = <String, List<String>>{};
    if (data is Map) {
      for (final k in const ['message', 'detail', 'error']) {
        if (data[k] is String) {
          msg = data[k] as String;
          break;
        }
      }
      final errs = data['errors'] is Map ? data['errors'] as Map : data;
      errs.forEach((k, v) {
        if (const {'message', 'detail', 'error', 'code', 'errors'}.contains(k)) return;
        if (v is List) {
          fields['$k'] = v.map((x) => '$x').toList();
        } else if (v is String) {
          fields['$k'] = [v];
        }
      });
    } else if (data is List && data.isNotEmpty) {
      msg = '${data.first}';
    }
    msg ??= fields.isNotEmpty
        ? fields.entries
            .map((e) => e.key == 'non_field_errors'
                ? e.value.join(' ')
                : '${_label(e.key)}: ${e.value.join(' ')}')
            .join('\n')
        : switch (status) {
            401 => 'Please sign in again.',
            403 => 'You are not allowed to do this.',
            404 => 'Not found.',
            413 => 'File is too large.',
            429 => 'Too many attempts. Try again shortly.',
            _ => 'Something went wrong.',
          };
    return ApiError(status, msg, fields);
  }

  static String _label(String k) {
    final s = k.replaceAll('_', ' ');
    return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
  }

  @override
  String toString() => 'ApiError($status, $message)';
}

class Paged<T> {
  Paged(this.items, this.count, this.page, this.totalPages, this.extra);
  final List<T> items;
  final int count, page, totalPages;
  final J extra; // e.g. `unread` for notifications
  bool get hasMore => page < totalPages;

  factory Paged.from(J m, T Function(J) f) => Paged(
        ((m['results'] as List?) ?? const [])
            .map((e) => f(Map<String, dynamic>.from(e as Map)))
            .toList(),
        (m['count'] as num?)?.toInt() ?? 0,
        (m['current_page'] as num?)?.toInt() ?? 1,
        (m['total_pages'] as num?)?.toInt() ?? 1,
        m,
      );
}

class TokenStore {
  TokenStore([FlutterSecureStorage? s]) : _s = s ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;
  String? access, refresh;

  bool get hasTokens => refresh != null;

  Future<void> load() async {
    try {
      access = await _s.read(key: 'access');
      refresh = await _s.read(key: 'refresh');
    } catch (_) {
      access = refresh = null;
    }
  }

  Future<void> save({String? access, String? refresh}) async {
    if (access != null) {
      this.access = access;
      await _s.write(key: 'access', value: access);
    }
    if (refresh != null) {
      this.refresh = refresh;
      await _s.write(key: 'refresh', value: refresh);
    }
  }

  Future<void> clear() async {
    access = refresh = null;
    try {
      await _s.delete(key: 'access');
      await _s.delete(key: 'refresh');
    } catch (_) {}
  }
}

class ApiClient {
  ApiClient({required String baseUrl, required this.tokens, this.onLoggedOut})
      : dio = Dio(BaseOptions(
          baseUrl: '$baseUrl/api/v1',
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
          headers: {'Accept': 'application/json'},
        )) {
    _plain = Dio(BaseOptions(baseUrl: dio.options.baseUrl));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (o, h) {
        if (o.extra['auth'] != false && tokens.access != null) {
          o.headers['Authorization'] = 'Bearer ${tokens.access}';
        }
        h.next(o);
      },
      onError: (err, h) async {
        final o = err.requestOptions;
        if (err.response?.statusCode == 401 &&
            o.extra['auth'] != false &&
            o.extra['retried'] != true &&
            tokens.refresh != null) {
          if (await _refresh()) {
            o.headers['Authorization'] = 'Bearer ${tokens.access}';
            o.extra['retried'] = true;
            try {
              return h.resolve(await dio.fetch(o));
            } on DioException catch (e) {
              return h.next(e);
            }
          }
          await tokens.clear();
          onLoggedOut?.call();
        }
        h.next(err);
      },
    ));
  }

  final Dio dio;
  late final Dio _plain;
  final TokenStore tokens;
  final void Function()? onLoggedOut;
  Future<bool>? _refreshing;

  Future<bool> _refresh() => _refreshing ??= () async {
        try {
          final r = await _plain.post('/auth/token/refresh/',
              data: {'refresh': tokens.refresh});
          final m = r.data as Map;
          await tokens.save(
              access: m['access'] as String?, refresh: m['refresh'] as String?);
          return m['access'] != null;
        } catch (_) {
          return false;
        } finally {
          _refreshing = null;
        }
      }();

  Future<T> _run<T>(Future<Response<dynamic>> Function() f, T Function(dynamic) map) async {
    try {
      final r = await f();
      return map(r.data);
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  Options _o(bool auth, [Map<String, dynamic>? headers]) =>
      Options(extra: {'auth': auth}, headers: headers);

  J _m(dynamic d) =>
      d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};

  Future<J> getMap(String p, {Map<String, dynamic>? q}) => _run(
      () => dio.get(p, queryParameters: _clean(q)), _m);

  Future<List<dynamic>> getList(String p, {Map<String, dynamic>? q}) => _run(
      () => dio.get(p, queryParameters: _clean(q)),
      (d) => d is List ? d : ((d is Map ? d['results'] : null) as List? ?? []));

  Future<J> postMap(String p,
          {Object? body, bool auth = true, Map<String, dynamic>? headers}) =>
      _run(() => dio.post(p, data: body, options: _o(auth, headers)), _m);

  Future<J> patchMap(String p, {Object? body}) =>
      _run(() => dio.patch(p, data: body), _m);

  Future<J> putMap(String p, {Object? body}) =>
      _run(() => dio.put(p, data: body), _m);

  Future<void> delete(String p, {Object? body}) =>
      _run(() => dio.delete(p, data: body), (_) {});

  Future<Uint8List> getBytes(String p) => _run(
      () => dio.get(p, options: Options(responseType: ResponseType.bytes)),
      (d) => Uint8List.fromList((d as List).cast<int>()));

  /// Multipart PATCH (e.g. profile photo + other fields).
  Future<J> patchForm(String p, Map<String, dynamic> fields,
      {Map<String, String> files = const {}}) async {
    final form = FormData.fromMap({
      for (final e in fields.entries)
        if (e.value != null) e.key: e.value,
    });
    for (final e in files.entries) {
      form.files.add(MapEntry(e.key, await MultipartFile.fromFile(e.value)));
    }
    return _run(() => dio.patch(p, data: form), _m);
  }

  Future<J> upload(String p, Map<String, dynamic> fields,
      {Map<String, String> files = const {}, void Function(int, int)? onProgress}) async {
    final form = FormData.fromMap({
      for (final e in fields.entries)
        if (e.value != null) e.key: e.value,
    });
    for (final e in files.entries) {
      form.files.add(MapEntry(e.key, await MultipartFile.fromFile(e.value)));
    }
    return _run(() => dio.post(p, data: form, onSendProgress: onProgress), _m);
  }

  Map<String, dynamic>? _clean(Map<String, dynamic>? q) => q == null
      ? null
      : {
          for (final e in q.entries)
            if (e.value != null && '${e.value}'.isNotEmpty) e.key: e.value
        };
}
