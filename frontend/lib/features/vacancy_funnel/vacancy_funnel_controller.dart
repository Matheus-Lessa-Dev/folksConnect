import 'package:flutter/foundation.dart';

import '../../core/network/api_client.dart';
import '../../core/funnel_stages.dart';
import '../settings/settings_controller.dart';
import 'vacancy.dart';

class VacancyFunnelController extends ChangeNotifier {
  VacancyFunnelController({
    this.apiClient,
    List<FunnelVacancy>? vacancies,
    DateTime? now,
    FunnelStages? stages,
    this.settings,
  }) : stages = stages ?? settings?.stages ?? FunnelStages(),
       _ownsStages = stages == null && settings == null,
       _vacancies = List.of(vacancies ?? (apiClient != null ? [] : demoVacancies(now ?? DateTime.now()))) {
    this.stages.addListener(_stagesChanged);
    if (settings != null) {
      settings!.addListener(notifyListeners);
    }
  }

  final ApiClient? apiClient;
  final FunnelStages stages;
  final SettingsController? settings;
  final bool _ownsStages;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  Future<void> fetchVacancies() async {
    if (apiClient == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      final response = await apiClient!.get('/vagas') as List;

      if (response.isNotEmpty) {
        final loaded = response
            .map((item) => FunnelVacancy.fromJson(item as Map<String, dynamic>))
            .toList();
        _vacancies
          ..clear()
          ..addAll(loaded);
      }
    } catch (e) {
      debugPrint('Erro ao carregar vagas: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  final List<FunnelVacancy> _vacancies;

  final List<VacancyClient> _clients = [
    const VacancyClient(company: 'Faculdade Donaduzzi'),
    const VacancyClient(company: 'Meta'),
    const VacancyClient(company: 'Spotty'),
  ];

  int _sequence = 0;

  static const assignees = [
    'Eduarda - Analista',
    'Ana Munaro - Assistente',
    'Joabe - Analista',
    'Matheus - Gerente',
  ];

  List<FunnelVacancy> get vacancies => List.unmodifiable(_vacancies);

  List<VacancyClient> get clients {
    if (settings == null) return List.unmodifiable(_clients);
    final existing = _clients.map((c) => c.company.trim().toLowerCase()).toSet();
    final extra = settings!.companies
        .where((c) => !existing.contains(c.trim().toLowerCase()))
        .map((c) => VacancyClient(company: c));
    return List.unmodifiable([..._clients, ...extra]);
  }

  void _stagesChanged() {
    for (var index = 0; index < _vacancies.length; index++) {
      final vacancy = _vacancies[index];

      _vacancies[index] = FunnelVacancy(
        id: vacancy.id,
        role: vacancy.role,
        company: vacancy.company,
        assignee: vacancy.assignee,
        stage: stages.remapPrevious(vacancy.stage),
        applicants: vacancy.applicants,
        idealPercentage: vacancy.idealPercentage,
        screeningErrors: vacancy.screeningErrors,
        start: vacancy.start,
        end: vacancy.end,
        profile: vacancy.profile,
        channels: vacancy.channels,
      );
    }

    notifyListeners();
  }

  @override
  void dispose() {
    stages.removeListener(_stagesChanged);
    if (settings != null) {
      settings!.removeListener(notifyListeners);
    }

    if (_ownsStages) {
      stages.dispose();
    }

    super.dispose();
  }

  void updateDetails(
    FunnelVacancy vacancy, {
    required DateTime start,
    required DateTime end,
    required String profile,
    required List<String> channels,
    int? applicants,
    int? idealPercentage,
    int? screeningErrors,
  }) {
    final index = _vacancies.indexWhere((item) => item.id == vacancy.id);

    if (index == -1) return;

    if (end.isBefore(start)) {
      throw ArgumentError('O fim deve ser igual ou posterior ao início.');
    }

    if (profile.trim().isEmpty) {
      throw ArgumentError('Informe o perfil desejado.');
    }

    final current = _vacancies[index];

    _vacancies[index] = FunnelVacancy(
      id: current.id,
      role: current.role,
      company: current.company,
      assignee: current.assignee,
      stage: current.stage,
      applicants: applicants ?? current.applicants,
      idealPercentage: idealPercentage ?? current.idealPercentage,
      screeningErrors: screeningErrors ?? current.screeningErrors,
      start: start,
      end: end,
      profile: profile.trim(),
      channels: List.unmodifiable(channels),
    );

    notifyListeners();
  }

  void addClient(VacancyClient client) {
    final company = client.company.trim();

    if (company.isEmpty) {
      throw ArgumentError('Informe a empresa.');
    }

    if (_clients.any(
      (item) => item.company.trim().toLowerCase() == company.toLowerCase(),
    )) {
      throw ArgumentError('Este cliente já está cadastrado.');
    }

    _clients.add(client);
    settings?.addCompany(company);
    notifyListeners();
  }

  void updateClient(VacancyClient client) {
    final company = client.company.trim();
    if (company.isEmpty) {
      throw ArgumentError('Informe a empresa.');
    }
    final index = _clients.indexWhere(
      (item) => item.company.trim().toLowerCase() == company.toLowerCase(),
    );
    if (index >= 0) {
      _clients[index] = client;
    } else {
      _clients.add(client);
    }
    settings?.addCompany(company);
    notifyListeners();
  }

  void add({
    required String role,
    required String company,
    required String profile,
    required String assignee,
    required DateTime start,
    required DateTime end,
    required List<String> channels,
  }) {
    if (role.trim().isEmpty || profile.trim().isEmpty) {
      throw ArgumentError('Informe o cargo e o perfil desejado.');
    }

    if (!clients.any((client) => client.company.trim().toLowerCase() == company.trim().toLowerCase()) ||
        !assignees.contains(assignee)) {
      throw ArgumentError('Selecione um cliente e um responsável válidos.');
    }

    if (end.isBefore(start)) {
      throw ArgumentError('O fim deve ser igual ou posterior ao início.');
    }

    if (channels.isEmpty || channels.any((channel) => channel.trim().isEmpty)) {
      throw ArgumentError('Selecione ao menos um canal de divulgação.');
    }

    final newVacancy = FunnelVacancy(
      id: 'vacancy-${DateTime.now().microsecondsSinceEpoch}-${_sequence++}',
      role: role.trim(),
      company: company.trim(),
      profile: profile.trim(),
      assignee: assignee,
      start: start,
      end: end,
      channels: List.unmodifiable(channels),
    );

    _vacancies.add(newVacancy);

    settings?.addJobRole(role.trim());
    notifyListeners();

    if (apiClient != null) {
      apiClient!.post('/vagas', {
        'cargo': role.trim(),
        'empresa': company.trim(),
        'perfil': profile.trim(),
        'responsavel': assignee,
      }).catchError((e) {
        debugPrint('Erro ao salvar vaga no backend: $e');
      });
    }
  }

  static List<FunnelVacancy> demoVacancies(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);

    return [
      FunnelVacancy(
        id: 'demo-financial',
        role: 'Analista Financeiro Jr.',
        company: 'Faculdade Donaduzzi',
        profile: 'Análise financeira e organização de indicadores.',
        assignee: assignees.first,
        start: today.subtract(const Duration(days: 9)),
        end: today.subtract(const Duration(days: 1)),
        stage: 1,
        applicants: 26,
        idealPercentage: 58,
      ),
      FunnelVacancy(
        id: 'demo-developer',
        role: 'Desenvolvedor Sênior',
        company: 'Meta',
        profile: 'Desenvolvimento e manutenção de sistemas.',
        assignee: assignees.first,
        start: today.subtract(const Duration(days: 3)),
        end: today.add(const Duration(days: 12)),
        stage: 1,
        applicants: 50,
        idealPercentage: 25,
      ),
      FunnelVacancy(
        id: 'demo-helpdesk',
        role: 'HelpDesk',
        company: 'Spotty',
        profile: 'Suporte técnico e atendimento ao usuário.',
        assignee: assignees.first,
        start: today.subtract(const Duration(days: 4)),
        end: today.add(const Duration(days: 2)),
        stage: 2,
        applicants: 38,
        idealPercentage: 41,
      ),
    ];
  }
}
