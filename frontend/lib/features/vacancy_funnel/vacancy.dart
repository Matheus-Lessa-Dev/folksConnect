/// Modelo de apresentação; não representa o contrato do banco ou da API.
class FunnelVacancy {
  const FunnelVacancy({
    required this.id,
    required this.role,
    required this.company,
    required this.profile,
    required this.assignee,
    required this.start,
    required this.end,
    this.channels = const [],
    this.stage = 0,
    this.applicants = 0,
    this.idealPercentage = 0,
    this.screeningErrors = 0,
  });

  final String id;
  final String role;
  final String company;
  final String profile;
  final String assignee;
  final DateTime start;
  final DateTime end;
  final List<String> channels;

  /// Posição da etapa na lista de etapas do funil (Configurações).
  final int stage;
  final int applicants;
  final int idealPercentage;
  final int screeningErrors;

  FunnelVacancy withStage(int value) => FunnelVacancy(
    id: id,
    role: role,
    company: company,
    profile: profile,
    assignee: assignee,
    start: start,
    end: end,
    channels: channels,
    stage: value,
    applicants: applicants,
    idealPercentage: idealPercentage,
    screeningErrors: screeningErrors,
  );

  int daysOpen(DateTime now) => _day(now).difference(_day(start)).inDays;

  VacancyDeadline deadline(DateTime now) {
    final remaining = _day(end).difference(_day(now)).inDays;
    if (remaining < 0) return VacancyDeadline.overdue;
    if (remaining <= 3) return VacancyDeadline.closing;
    return VacancyDeadline.onTime;
  }

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  factory FunnelVacancy.fromJson(Map<String, dynamic> json) {
    return FunnelVacancy(
      id: json['id'] is int
          ? 'vacancy-${json['id']}'
          : (json['id'] as String? ?? 'vacancy-${DateTime.now().millisecondsSinceEpoch}'),
      role: json['cargo'] as String? ?? 'Analista',
      company: json['empresa'] as String? ?? 'Empresa Padrão',
      profile: json['perfil'] as String? ?? '',
      assignee: json['responsavel'] as String? ?? 'Eduarda - Analista',
      start: DateTime.now().subtract(const Duration(days: 5)),
      end: DateTime.now().add(const Duration(days: 10)),
      stage: json['estagio'] as int? ?? 0,
      applicants: json['inscritos'] as int? ?? 0,
      idealPercentage: json['candidatos_ideais'] as int? ?? 0,
      screeningErrors: json['erros_triagem'] as int? ?? 0,
    );
  }
}

enum VacancyDeadline {
  overdue('Atrasado'),
  onTime('Em dia'),
  closing('Perto de Fechar');

  const VacancyDeadline(this.label);
  final String label;
}

class VacancyClient {
  const VacancyClient({
    required this.company,
    this.cnpj = '',
    this.representative = '',
    this.contact = '',
    this.email = '',
  });

  final String company;
  final String cnpj;
  final String representative;
  final String contact;
  final String email;
}
