import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'helpers.dart';

class AuthState {
  final M? user;
  final bool ready; // false until the stored session has been checked
  const AuthState({this.user, this.ready = false});
  String? get role => user?['role'] as String?;
}

class AuthController extends StateNotifier<AuthState> {
  final Ref ref;
  AuthController(this.ref) : super(const AuthState()) {
    TokenStore.onExpired = () => state = const AuthState(ready: true);
    _init();
  }
  Dio get _dio => ref.read(dioProvider);

  Future<void> _init() async {
    await TokenStore.load();
    if (TokenStore.access == null) { state = const AuthState(ready: true); return; }
    try {
      final r = await _dio.get('/auth/me');
      state = AuthState(user: asMap(r.data['user']), ready: true);
    } catch (_) {
      await TokenStore.clear();
      state = const AuthState(ready: true);
    }
  }

  Future<String?> login(String email, String password) async {
    try {
      final r = await _dio.post('/auth/login', data: {'email': email.trim(), 'password': password});
      await TokenStore.save(r.data['accessToken'], r.data['refreshToken']);
      state = AuthState(user: asMap(r.data['user']), ready: true);
      return null;
    } catch (e) { return errMsg(e); }
  }

  /// Returns (error, info). Doctors get an info message (awaiting approval) instead of a session.
  Future<({String? error, String? info})> register(FormData fd) async {
    try {
      final r = await _dio.post('/auth/register', data: fd);
      if (r.data['accessToken'] != null) {
        await TokenStore.save(r.data['accessToken'], r.data['refreshToken']);
        state = AuthState(user: asMap(r.data['user']), ready: true);
        return (error: null, info: null);
      }
      return (error: null, info: r.data['message'] as String?);
    } catch (e) { return (error: errMsg(e), info: null); }
  }

  Future<void> logout() async {
    try { await _dio.post('/auth/logout'); } catch (_) {}
    await TokenStore.clear();
    state = const AuthState(ready: true);
  }

  void updateUser(M u) => state = AuthState(user: u, ready: true);
}

final authProvider = StateNotifierProvider<AuthController, AuthState>((ref) => AuthController(ref));
