import 'package:flutter/foundation.dart';

import '../../core/network/api_client.dart';
import '../../core/funnel_stages.dart';
import '../settings/settings_controller.dart';
import 'task.dart';

class KanbanController extends ChangeNotifier {
  KanbanController({
    this.apiClient,
    List<KanbanTask>? tasks,
    DateTime Function()? now,
    FunnelStages? stages,
    this.settings,
  }) : stages = stages ?? settings?.stages ?? FunnelStages(),
       _ownsStages = stages == null && settings == null,
       _tasks = List.of(tasks ?? (apiClient != null ? [] : demoTasks())),
       _now = now ?? DateTime.now {
    if (settings != null && !identical(settings!.stages, this.stages)) {
      throw ArgumentError(
        'Kanban e configurações devem compartilhar os mesmos estágios.',
      );
    }

    if (settings == null) {
      this.stages.addListener(_stagesChanged);
    } else {
      settings!.addListener(_configurationChanged);
    }
  }

  final ApiClient? apiClient;
  final FunnelStages stages;
  final SettingsController? settings;
  final bool _ownsStages;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  Future<void> fetchTasks() async {
    if (apiClient == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      final response = await apiClient!.get('/tarefas') as List;

      if (response.isNotEmpty) {
        final loaded = response
            .map((item) => KanbanTask.fromJson(item as Map<String, dynamic>))
            .toList();
        _tasks
          ..clear()
          ..addAll(loaded);
      }
    } catch (e) {
      debugPrint('Erro ao buscar tarefas: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addTaskRemote(KanbanTask task) async {
    add(task);

    if (apiClient == null) return;

    try {
      final statusCode = task.status == BoardStatus.inProgress
          ? 'em_andamento'
          : task.status == BoardStatus.waiting
              ? 'aguardando'
              : task.status == BoardStatus.done
                  ? 'concluido'
                  : 'a_fazer';

      final response = await apiClient!.post('/tarefas', {
        'titulo': task.title,
        'projeto': task.project,
        'empresa': task.company,
        'responsavel': task.assignee,
        'prioridade': task.priority.name,
        'status': statusCode,
      });

      if (response != null && response is Map && response.containsKey('id')) {
        final newId = response['id'] as String;
        final index = _tasks.indexWhere((item) => item.id == task.id);
        if (index >= 0) {
          _tasks[index] = task.copyWith(id: newId);
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Erro ao salvar tarefa no backend: $e');
    }
  }

  static const projects = [
    'Recrutamento',
    'Triagem',
    'Consultoria',
    'Financeiro',
    'Mentoria',
  ];

  static const defaultCompanies = ['Faculdade Donaduzzi', 'Meta', 'Spotty'];

  List<String> get companies => settings?.companies ?? defaultCompanies;

  static const defaultRoles = [
    'Analista Financeiro Jr.',
    'Desenvolvedor Sênior',
    'HelpDesk',
  ];

  List<String> get roles => settings?.jobRoles ?? defaultRoles;

  static const assignees = [
    'Ana Munaro — Assistente',
    'Joabe — Analista',
    'Eduarda — Analista',
    'Matheus — Gerente',
  ];

  static const defaultChecklist = [
    ChecklistItem('Coletar currículos inscritos'),
    ChecklistItem('Filtrar por requisitos mínimos'),
    ChecklistItem('Marcar candidatos para entrevista'),
    ChecklistItem('Registrar motivo de reprovação dos demais'),
  ];

  final List<KanbanTask> _tasks;
  final DateTime Function() _now;

  String _filter = 'Todos';
  bool _listView = false;
  int _sequence = 0;

  final List<String> _kanbanStages = const [
    'A fazer',
    'Em andamento',
    'Aguardando',
    'Concluído',
  ];

  DateTime _filterStartDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );
  DateTime _filterEndDate = DateTime(
    DateTime.now().year,
    DateTime.now().month + 1,
    0,
    23,
    59,
    59,
  );

  DateTime get filterStartDate => _filterStartDate;
  DateTime get filterEndDate => _filterEndDate;

  void setDateFilter(DateTime start, DateTime end) {
    _filterStartDate = DateTime(start.year, start.month, start.day);
    _filterEndDate = DateTime(end.year, end.month, end.day, 23, 59, 59);
    notifyListeners();
  }

  String get filter => _filter;
  bool get listView => _listView;

  List<BoardStatus> get boardStatuses =>
      (settings?.kanbanStages ?? _kanbanStages)
          .map((label) => BoardStatus(label))
          .toList();

  List<KanbanTask> get tasks => List.unmodifiable(_tasks);

  List<KanbanTask> get visibleTasks => _tasks
      .where((task) {
        final matchesProject = _filter == 'Todos' || task.project == _filter;
        final matchesDate =
            task.start.isBefore(
              _filterEndDate.add(const Duration(seconds: 1)),
            ) &&
            task.end.isAfter(
              _filterStartDate.subtract(const Duration(seconds: 1)),
            );
        return matchesProject && matchesDate;
      })
      .toList(growable: false);

  List<ChecklistItem> get configuredChecklist => settings == null
      ? defaultChecklist
      : settings!.checklist.map((title) => ChecklistItem(title)).toList();

  void _stagesChanged() {
    for (var index = 0; index < _tasks.length; index++) {
      final task = _tasks[index];

      _tasks[index] = task.copyWith(stage: stages.remapPrevious(task.stage));
    }

    notifyListeners();
  }

  void _configurationChanged() {
    final order = settings!.checklist;

    for (var index = 0; index < _tasks.length; index++) {
      final task = _tasks[index];
      final items = task.checklist.indexed.toList();

      items.sort((a, b) {
        final ai = order.indexOf(a.$2.title);
        final bi = order.indexOf(b.$2.title);

        final comparison = (ai < 0 ? order.length : ai).compareTo(
          bi < 0 ? order.length : bi,
        );

        return comparison == 0 ? a.$1.compareTo(b.$1) : comparison;
      });

      _tasks[index] = task.copyWith(
        stage: stages.remapPrevious(task.stage),
        checklist: items.map((item) => item.$2).toList(),
      );
    }

    notifyListeners();
  }

  @override
  void dispose() {
    if (settings == null) {
      stages.removeListener(_stagesChanged);
    } else {
      settings!.removeListener(_configurationChanged);
    }

    if (_ownsStages) {
      stages.dispose();
    }

    super.dispose();
  }

  void filterBy(String project) {
    _filter = project;
    notifyListeners();
  }

  void setListView(bool value) {
    _listView = value;
    notifyListeners();
  }

  String nextId() =>
      'task-${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';

  void add(KanbanTask task) {
    if (task.end.isBefore(task.start)) {
      throw ArgumentError('O fim deve ser igual ou posterior ao início.');
    }

    _tasks.add(
      task.status == BoardStatus.done && task.completedAt == null
          ? task.copyWith(completedAt: _now())
          : task,
    );

    if (_filter != 'Todos' && _filter != task.project) {
      _filter = task.project;
    }

    notifyListeners();

    if (apiClient != null) {
      final statusCode = task.status == BoardStatus.inProgress
          ? 'em_andamento'
          : task.status == BoardStatus.waiting
              ? 'aguardando'
              : task.status == BoardStatus.done
                  ? 'concluido'
                  : 'a_fazer';

      apiClient!.post('/tarefas', {
        'titulo': task.title,
        'projeto': task.project,
        'empresa': task.company,
        'responsavel': task.assignee,
        'prioridade': task.priority.name,
        'status': statusCode,
      }).catchError((e) {
        debugPrint('Erro ao salvar tarefa no backend: $e');
      });
    }
  }

  void remove(String id) {
    _tasks.removeWhere((task) => task.id == id);
    notifyListeners();

    if (apiClient != null) {
      apiClient!.delete('/tarefas/$id').catchError((e) {
        debugPrint('Erro ao excluir tarefa no backend: $e');
      });
    }
  }

  void update(KanbanTask task) {
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index < 0) return;

    final previous = _tasks[index];

    _tasks[index] = task.status == BoardStatus.done
        ? task.copyWith(
            completedAt: previous.status == BoardStatus.done
                ? previous.completedAt ?? _now()
                : _now(),
          )
        : task.copyWith();

    notifyListeners();

    if (apiClient != null) {
      final label = task.status.label.toLowerCase();
      final statusCode = switch (label) {
        'em andamento' || 'em_andamento' => 'em_andamento',
        'aguardando' => 'aguardando',
        'concluído' || 'concluido' => 'concluido',
        _ => 'a_fazer',
      };

      debugPrint('Enviando PATCH /tarefas/${task.id} com status $statusCode...');
      apiClient!.patch('/tarefas/${task.id}', {
        'status': statusCode,
        'estagio': task.stage,
      }).then((res) {
        debugPrint('PATCH /tarefas/${task.id} concluído com sucesso: $res');
      }).catchError((e) {
        debugPrint('Erro ao atualizar tarefa no backend: $e');
      });
    } else {
      debugPrint('apiClient está nulo no KanbanController, PATCH não enviado.');
    }
  }

  void advance(String id, int stage, String assignee) {
    final task = _tasks.firstWhere((item) => item.id == id);

    if (!stages.following(task.stage).contains(stage)) {
      throw ArgumentError('Selecione uma etapa posterior à etapa atual.');
    }

    update(task.copyWith(stage: stage, assignee: assignee));
  }

  static List<KanbanTask> demoTasks() {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);

    return [
      KanbanTask(
        id: 'demo-screening',
        title: 'Triagem — Analista Financeiro Jr.',
        project: 'Recrutamento',
        company: defaultCompanies.first,
        role: defaultRoles.first,
        assignee: assignees[1],
        start: day,
        end: day.add(const Duration(days: 2)),
        priority: TaskPriority.high,
        description:
            'Fazer a triagem inicial de currículos recebidos, checar aderência ao perfil da vaga e sinalizar candidatos aptos para entrevista com o analista.',
        checklist: defaultChecklist,
      ),
      KanbanTask(
        id: 'demo-triage',
        title: 'Triagem de currículos',
        project: 'Triagem',
        company: defaultCompanies[1],
        role: defaultRoles[1],
        assignee: assignees.first,
        start: day,
        end: day.add(const Duration(days: 3)),
        priority: TaskPriority.low,
        checklist: defaultChecklist,
      ),
      KanbanTask(
        id: 'demo-consulting',
        title: 'Consultoria — acompanhamento da equipe',
        project: 'Consultoria',
        company: defaultCompanies[2],
        role: defaultRoles[2],
        assignee: assignees[2],
        start: day,
        end: day.add(const Duration(days: 4)),
        status: BoardStatus.inProgress,
      ),
      KanbanTask(
        id: 'demo-interview',
        title: 'Entrevistas — Desenvolvedor Sênior',
        project: 'Recrutamento',
        company: defaultCompanies[1],
        role: defaultRoles[1],
        assignee: assignees[1],
        start: day,
        end: day.add(const Duration(days: 5)),
        status: BoardStatus.inProgress,
        stage: 1,
        priority: TaskPriority.high,
        checklist: defaultChecklist,
      ),
    ];
  }
}
