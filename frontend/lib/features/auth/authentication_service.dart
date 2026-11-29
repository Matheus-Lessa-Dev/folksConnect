import '../../core/network/api_client.dart';

abstract interface class AuthenticationService {
  Future<String?> signIn({required String username, required String password});
}

class AuthenticationUnavailable implements Exception {
  const AuthenticationUnavailable();
}

class InvalidCredentials implements Exception {
  const InvalidCredentials();
}

/// Explicit local demo account requested for previewing the application.
/// This does not create a backend session or authorize access to real data.
class DemoAuthenticationService implements AuthenticationService {
  const DemoAuthenticationService();

  @override
  Future<String?> signIn({
    required String username,
    required String password,
  }) async {
    final clean = username.trim().toLowerCase();
    const validEmails = {
      'joabe@gmail.com': 'Joabe',
      'ana@example.com': 'Ana Munaro',
      'matheus@example.com': 'Matheus Lessa',
      'eduarda@example.com': 'Eduarda Oliveira',
      'joao@example.com': 'João Francisco',
    };
    if (!validEmails.containsKey(clean) || password != '12345') {
      throw const InvalidCredentials();
    }
    return validEmails[clean];
  }
}

/// Fallback for callers that have not configured an authentication service.
class UnavailableAuthenticationService implements AuthenticationService {
  const UnavailableAuthenticationService();

  @override
  Future<String?> signIn({required String username, required String password}) {
    return Future<String?>.error(const AuthenticationUnavailable());
  }
}

class HttpAuthenticationService implements AuthenticationService {
  const HttpAuthenticationService(this.apiClient);

  final ApiClient apiClient;

  @override
  Future<String?> signIn({
    required String username,
    required String password,
  }) async {
    try {
      final response = await apiClient.post('/auth/login', {
        'email': username,
        'senha': password,
      });

      final token = response['token'] as String?;
      final usuario = response['usuario'] as Map<String, dynamic>?;
      final nome = usuario?['nome'] as String?;

      if (token != null) {
        apiClient.setToken(token);
        return nome ?? username.split('@').first;
      } else {
        throw const InvalidCredentials();
      }
    } catch (_) {
      throw const InvalidCredentials();
    }
  }
}
