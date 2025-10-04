import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/api_service.dart';

class AuthState {
  final String? token;
  final bool isAuthenticated;

  AuthState({this.token, this.isAuthenticated = false});

  AuthState copyWith({String? token, bool? isAuthenticated}) {
    return AuthState(
      token: token ?? this.token,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final ApiService apiService;
  final FlutterSecureStorage secureStorage = const FlutterSecureStorage();

  AuthNotifier(this.apiService) : super(AuthState(isAuthenticated: false)) {
    _loadToken();
  }

  Future<void> _loadToken() async {
    final savedToken = await secureStorage.read(key: "token");
    if (savedToken != null) {
      apiService.setToken(savedToken);
      state = AuthState(token: savedToken, isAuthenticated: true);
    }
  }

  Future<bool> login(String username, String password) async {
    final token = await apiService.login(username, password);
    if (token != null) {
      await secureStorage.write(key: "token", value: token);
      apiService.setToken(token);
      state = AuthState(token: token, isAuthenticated: true);
      return true;
    }
    return false;
  }

  Future<void> logout() async {
    await apiService.logout();
    await secureStorage.delete(key: "token");
    state = AuthState(token: null, isAuthenticated: false);
  }
}

final apiServiceProvider = Provider<ApiService>((ref) {
  return ApiService();
});

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) {
    final apiService = ref.read(apiServiceProvider);
    return AuthNotifier(apiService);
  },
);
