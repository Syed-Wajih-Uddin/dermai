import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';

class TokenStore {
  static String? access;
  static String? refresh;
  static void Function()? onExpired;

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    access = p.getString('access');
    refresh = p.getString('refresh');
  }

  static Future<void> save(String a, String r) async {
    access = a; refresh = r;
    final p = await SharedPreferences.getInstance();
    await p.setString('access', a);
    await p.setString('refresh', r);
  }

  static Future<void> clear() async {
    access = null; refresh = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('access');
    await p.remove('refresh');
  }
}

String errMsg(Object e) {
  if (e is DioException) {
    final d = e.response?.data;
    if (d is Map && d['message'] != null) return d['message'].toString();
    if (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout) {
      return 'Cannot reach the server. Please check that the backend is running.';
    }
    return e.message ?? 'Request failed';
  }
  return e.toString();
}

// NOTE (Flutter web): for requests WITHOUT a body the browser adapter applies connectTimeout to the whole request, so it must be
// longer than the slowest call (Qwen / model loading). Long POST/PATCH calls also send `data: {}` to be safe.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(BaseOptions(baseUrl: Config.apiUrl, connectTimeout: const Duration(seconds: 180), receiveTimeout: const Duration(seconds: 180)));
  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (o, h) {
      if (TokenStore.access != null) o.headers['Authorization'] = 'Bearer ${TokenStore.access}';
      h.next(o);
    },
    onError: (e, h) async {
      final isAuthCall = e.requestOptions.path.contains('/auth/');
      if (e.response?.statusCode == 401 && TokenStore.refresh != null && !isAuthCall && e.requestOptions.extra['retried'] != true) {
        try {
          final r = await Dio(BaseOptions(baseUrl: Config.apiUrl)).post('/auth/refresh', data: {'refreshToken': TokenStore.refresh});
          await TokenStore.save(r.data['accessToken'], r.data['refreshToken']);
          final opts = e.requestOptions;
          opts.extra['retried'] = true;
          opts.headers['Authorization'] = 'Bearer ${TokenStore.access}';
          return h.resolve(await dio.fetch(opts));
        } catch (_) {
          await TokenStore.clear();
          TokenStore.onExpired?.call();
        }
      }
      h.next(e);
    },
  ));
  return dio;
});

extension DioRef on WidgetRef {
  Dio get dio => read(dioProvider);
}
