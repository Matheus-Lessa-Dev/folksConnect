import 'package:flutter/foundation.dart';

import '../../core/funnel_stages.dart';
import '../../core/network/api_client.dart';

class SettingsUser {
  SettingsUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.password = '12345',
    Set<String> permissions = const {},
  }) : permissions = Set.unmodifiable(permissions);

  final int id;
  final String name;
  final String email;
  final String role;
  final String password;
  final Set<String> permissions;

  SettingsUser withRole(String value) => SettingsUser(
    id: id,
    name: name,
    email: email,
    role: value,
    password: password,
    permissions: permissions,
  );
}

/// Dados de demonstracao, mantidos apenas na sessao autenticada.
/// Os papeis nao concedem autorizacao no backend.
class SettingsController extends ChangeNotifier {
  SettingsController({this.apiClient, FunnelStages? stages})
    : stages = stages ?? FunnelStages(),
      _ownsStages = stages == null {
    this.stages.addListener(notifyListeners);
  }

  final ApiClient? apiClient;
  final FunnelStages stages;
  final bool _ownsStages;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  Future<void> fetchUsers() async {
    if (apiClient == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      final response = await apiClient!.get('/usuarios') as List;

      if (response.isNotEmpty) {
        final loaded = response.map((item) {
          final map = item as Map<String, dynamic>;
          final role = map['cargo'] as String? ?? 'Assistente';
          return SettingsUser(
            id: map['id'] is int ? map['id'] : int.tryParse(map['id'].toString()) ?? 1,
            name: map['nome'] as String? ?? 'Usuário',
            email: map['email'] as String? ?? '',
            role: role,
            permissions: _rolePermissions[role] ?? availablePermissions.toSet(),
          );
        }).toList();
        _users = loaded;
      }
    } catch (e) {
      debugPrint('Erro ao buscar usuários: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  static const roles = ['Assistente', 'Gerente', 'Analista', 'Diretor'];

  static const availablePermissions = [
    'Importar Planilha',
    'Cadastrar Tarefas',
    'Cadastrar Vaga',
    'Editar Vaga',
    'Cadastrar Usuário',
    'Editar Usuário',
    'Cadastrar Etapas do Kanban',
    'Editar Etapas do Kanban',
    'Cadastrar Etapas do Funil de Vendas',
    'Editar Etapas do Funil de Vendas',
    'Cadastrar Etapas do CheckList',
    'Editar Etapas do CheckList',
    'Excluir Tarefas',
    'Editar Representante',
  ];

  final Map<String, Set<String>> _rolePermissions = {
    'Assistente': {'Cadastrar Tarefas'},
    'Analista': {'Cadastrar Tarefas', 'Cadastrar Vaga', 'Editar Vaga'},
    'Gerente': {
      'Cadastrar Tarefas',
      'Cadastrar Vaga',
      'Editar Vaga',
      'Cadastrar Etapas do Kanban',
      'Excluir Tarefas',
      'Editar Representante',
    },
    'Diretor': availablePermissions.toSet(),
  };

  Map<String, Set<String>> get rolePermissions => Map.unmodifiable(
        _rolePermissions.map((key, value) => MapEntry(key, Set.unmodifiable(value))),
      );

  void updateRolePermissions(String role, Set<String> permissions) {
    _rolePermissions[role] = Set.from(permissions);
    _users = [
      for (final user in _users)
        if (user.role == role)
          SettingsUser(
            id: user.id,
            name: user.name,
            email: user.email,
            role: user.role,
            password: user.password,
            permissions: permissions,
          )
        else
          user,
    ];
    notifyListeners();

    if (apiClient != null) {
      apiClient!.patch('/cargos/permissoes', {
        'cargo': role,
        'permissoes': permissions.toList(),
      }).catchError((e) {
        debugPrint('Erro ao atualizar permissões do cargo no backend: $e');
      });
    }
  }

  String? activeEmail;
  String? activeRole;

  bool can(String permission) {
    if (activeEmail != null) {
      final match = _users.where(
        (u) => u.email.trim().toLowerCase() == activeEmail!.trim().toLowerCase(),
      );
      if (match.isNotEmpty) {
        final userRole = match.first.role;
        final rolePerms = _rolePermissions[userRole];
        if (rolePerms != null) {
          return rolePerms.contains(permission);
        }
        return match.first.permissions.contains(permission);
      }
    }
    if (activeRole != null) {
      return _rolePermissions[activeRole]?.contains(permission) ?? false;
    }
    if (_users.isNotEmpty) {
      final userRole = _users.first.role;
      return _rolePermissions[userRole]?.contains(permission) ??
          _users.first.permissions.contains(permission);
    }
    return true;
  }

  String profileName = '';
  String profileEmail = '';
  String? profileRole;
  int _nextId = 5;
  List<SettingsUser> _users = [
    SettingsUser(
      id: 1,
      name: 'Ana Munaro',
      email: 'ana@example.com',
      role: 'Assistente',
    ),
    SettingsUser(
      id: 2,
      name: 'Matheus Lessa',
      email: 'matheus@example.com',
      role: 'Gerente',
    ),
    SettingsUser(
      id: 3,
      name: 'Eduarda Oliveira',
      email: 'eduarda@example.com',
      role: 'Analista',
    ),
    SettingsUser(
      id: 4,
      name: 'João Francisco',
      email: 'joao@example.com',
      role: 'Diretor',
    ),
  ];

  List<String> _kanbanStages = [
    'A fazer',
    'Em andamento',
    'Aguardando',
    'Concluído',
  ];

  List<String> _checklist = [
    'Coletar currículos inscritos',
    'Filtrar por requisitos mínimos',
    'Marcar candidatos para entrevista',
    'Registrar motivo de reprovação dos demais',
  ];

  final List<String> _companies = [
    'Faculdade Donaduzzi',
    'Meta',
    'Spotty',
  ];

  final List<String> _jobRoles = [
    'Analista Financeiro Jr.',
    'Desenvolvedor Sênior',
    'HelpDesk',
  ];

  List<SettingsUser> get users => List.unmodifiable(_users);
  List<String> get kanbanStages => List.unmodifiable(_kanbanStages);
  List<String> get funnelStages => stages.names;
  List<String> get checklist => List.unmodifiable(_checklist);
  List<String> get companies => List.unmodifiable(_companies);
  List<String> get jobRoles => List.unmodifiable(_jobRoles);

  void addCompany(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    if (!_companies.any((item) => item.toLowerCase() == clean.toLowerCase())) {
      _companies.add(clean);
      notifyListeners();
    }
  }

  void addJobRole(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    if (!_jobRoles.any((item) => item.toLowerCase() == clean.toLowerCase())) {
      _jobRoles.add(clean);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    stages.removeListener(notifyListeners);

    if (_ownsStages) {
      stages.dispose();
    }

    super.dispose();
  }

  void saveConfiguration({
    required List<String> kanban,
    required List<String> funnel,
    required List<String> checklist,
    List<int?>? funnelPreviousIndices,
  }) {
    List<String> validated(List<String> items) {
      final clean = items.map((item) => item.trim()).toList();

      if (clean.isEmpty ||
          clean.any((item) => item.isEmpty) ||
          clean.map((item) => item.toLowerCase()).toSet().length !=
              clean.length) {
        throw ArgumentError(
          'Cada seção precisa de itens preenchidos e sem repetição.',
        );
      }

      return clean;
    }

    // Valide todas as secoes antes de alterar o estado.
    final nextKanban = validated(kanban);
    final nextFunnel = validated(funnel);
    final nextChecklist = validated(checklist);

    _kanbanStages = nextKanban;
    _checklist = nextChecklist;
    stages.update(nextFunnel, previousIndices: funnelPreviousIndices);
    notifyListeners();
  }

  bool hasEmail(String email) => _users.any(
    (user) => user.email.toLowerCase() == email.trim().toLowerCase(),
  );

  void addUser({
    required String name,
    required String email,
    required String role,
    String password = '12345',
    Set<String>? permissions,
  }) {
    if (name.trim().isEmpty ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.trim()) ||
        !roles.contains(role) ||
        hasEmail(email)) {
      throw ArgumentError(
        'Dados de usuário inválidos ou e-mail já cadastrado.',
      );
    }

    final assignedPermissions = permissions ?? _rolePermissions[role] ?? const {};
    final newId = _nextId++;

    _users = [
      ..._users,
      SettingsUser(
        id: newId,
        name: name.trim(),
        email: email.trim(),
        role: role,
        password: password.trim().isEmpty ? '12345' : password.trim(),
        permissions: assignedPermissions,
      ),
    ];

    notifyListeners();

    if (apiClient != null) {
      apiClient!.post('/usuarios', {
        'nome': name.trim(),
        'email': email.trim(),
        'cargo': role,
        'senha': password.trim().isEmpty ? '12345' : password.trim(),
      }).catchError((e) {
        debugPrint('Erro ao criar usuário no backend: $e');
      });
    }
  }

  void changeRole(int id, String role) {
    if (!roles.contains(role)) {
      throw ArgumentError.value(role);
    }

    _users = [
      for (final user in _users)
        if (user.id == id)
          SettingsUser(
            id: user.id,
            name: user.name,
            email: user.email,
            role: role,
            password: user.password,
            permissions: _rolePermissions[role] ?? user.permissions,
          )
        else
          user,
    ];

    notifyListeners();

    if (apiClient != null) {
      apiClient!.patch('/usuarios/$id', {
        'cargo': role,
      }).catchError((e) {
        debugPrint('Erro ao atualizar cargo no backend: $e');
      });
    }
  }

  void removeUser(int id) {
    _users = _users.where((user) => user.id != id).toList();
    notifyListeners();

    if (apiClient != null) {
      apiClient!.delete('/usuarios/$id').catchError((e) {
        debugPrint('Erro ao excluir usuário no backend: $e');
      });
    }
  }
}
