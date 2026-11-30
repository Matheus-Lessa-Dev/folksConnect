import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/folks_theme.dart';
import '../../core/widgets/folks_navigation.dart';
import 'kanban_controller.dart';
import 'task.dart';
import 'widgets/kanban_widgets.dart';
import 'widgets/new_task_sheet.dart';
import 'widgets/task_details_sheet.dart';

class KanbanScreen extends StatefulWidget {
  const KanbanScreen({super.key, this.controller, this.onSignOut});
  final KanbanController? controller;
  final VoidCallback? onSignOut;

  @override
  State<KanbanScreen> createState() => _KanbanScreenState();
}

class _KanbanScreenState extends State<KanbanScreen> {
  late final _controller = widget.controller ?? KanbanController();
  final _horizontalScroll = ScrollController();

  void _scrollBoard(int direction) {
    if (!_horizontalScroll.hasClients) return;
    final position = _horizontalScroll.position;
    final target = (position.pixels + direction * 290).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _horizontalScroll.animateTo(
      target,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    _horizontalScroll.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final task = await showFolksSheet<KanbanTask>(
      context,
      NewTaskSheet(controller: _controller),
    );
    if (!mounted || task == null) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Tarefa criada.')));
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: DateTimeRange(
        start: _controller.filterStartDate,
        end: _controller.filterEndDate,
      ),
    );
    if (!mounted || picked == null) return;
    _controller.setDateFilter(picked.start, picked.end);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Período: ${shortDate(picked.start)} a ${shortDate(picked.end)}',
          ),
        ),
      );
  }

  void _open(KanbanTask task) => showFolksSheet<void>(
    context,
    TaskDetailsSheet(controller: _controller, taskId: task.id),
  );

  Future<void> _deleteTask(KanbanTask task) async {
    final canDelete = _controller.settings?.can('Excluir Tarefas') ?? true;
    if (!canDelete) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Você não possui permissão para excluir tarefas.'),
          ),
        );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Apagar tarefa?'),
        content: Text('Deseja realmente apagar a tarefa "${task.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Apagar', style: TextStyle(color: FolksColors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      _controller.remove(task.id);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tarefa apagada com sucesso.')),
      );
    }
  }

  Widget _card(KanbanTask task, {bool showStageLabels = false}) => TaskCard(
    task: task,
    stages: _controller.stages.names,
    boardStatuses: _controller.boardStatuses,
    showStageLabels: showStageLabels,
    onOpen: () => _open(task),
    onMove: (status) {
      _controller.update(task.copyWith(status: status));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tarefa movida para ${status.label}.')),
      );
    },
    onDelete: () => _deleteTask(task),
  );

  Widget _board() => LayoutBuilder(
    builder: (context, constraints) {
      final baseWidth = constraints.maxWidth < 700
          ? math.min(290.0, constraints.maxWidth * .84)
          : 290.0;
      // Preserve o espaco dos rotulos quando a fonte de acessibilidade aumenta.
      final width =
          baseWidth *
          math.max(1.0, MediaQuery.textScalerOf(context).scale(15) / 15);
      return Scrollbar(
        controller: _horizontalScroll,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _horizontalScroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _controller.boardStatuses.map((status) {
              final tasks = _controller.visibleTasks
                  .where((task) => task.status == status)
                  .toList();
              return SizedBox(
                width: width,
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.circle,
                            color: statusColor(status),
                            size: 12,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              status.label.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: FolksColors.muted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${tasks.length}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: FolksColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: tasks.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.only(top: 16),
                                child: Text(
                                  'Nenhuma tarefa nesta etapa.',
                                  style: TextStyle(
                                    color: FolksColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.only(bottom: 80),
                                itemCount: tasks.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 12),
                                itemBuilder: (_, index) => _card(tasks[index]),
                              ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      );
    },
  );

  Widget _list() {
    final tasks = _controller.visibleTasks;
    if (tasks.isEmpty) {
      return const Center(child: Text('Nenhuma tarefa neste projeto.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: tasks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, index) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              tasks[index].status.label,
              style: const TextStyle(color: FolksColors.muted, fontSize: 12),
            ),
          ),
          _card(tasks[index], showStageLabels: true),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(gradient: FolksTheme.background),
      child: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  MediaQuery.sizeOf(context).height < 500 ? 8 : 24,
                  16,
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Quadro de Tarefas',
                        style: FolksTheme.heading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!_controller.listView) ...[
                      IconButton(
                        tooltip: 'Colunas anteriores',
                        onPressed: () => _scrollBoard(-1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      IconButton(
                        tooltip: 'Próximas colunas',
                        onPressed: () => _scrollBoard(1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                    if (widget.onSignOut != null)
                      IconButton(
                        tooltip: 'Sair',
                        onPressed: widget.onSignOut,
                        icon: const Icon(
                          Icons.logout,
                          color: FolksColors.white,
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(
                height: MediaQuery.sizeOf(context).height < 500 ? 4 : 10,
              ),
              SizedBox(
                height: 48,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: KanbanController.projects.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, index) {
                    final label = index == 0
                        ? 'Todos'
                        : KanbanController.projects[index - 1];
                    return ChoiceChip(
                      label: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 11,
                          color: FolksColors.white,
                        ),
                      ),
                      selected: _controller.filter == label,
                      showCheckmark: false,
                      backgroundColor: FolksColors.card,
                      selectedColor: const Color(0xFF615271),
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      onSelected: (_) => _controller.filterBy(label),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Kanban')),
                      ButtonSegment(value: true, label: Text('Lista')),
                    ],
                    selected: {_controller.listView},
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      backgroundColor: FolksColors.card,
                      selectedBackgroundColor: const Color(0xFF514265),
                      side: const BorderSide(color: FolksColors.border),
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onSelectionChanged: (value) =>
                        _controller.setListView(value.first),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: _controller.listView ? _list() : _board(),
                    ),
                    Positioned(
                      right: 28,
                      bottom: 15,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          SizedBox(
                            width: 42,
                            height: 42,
                            child: FloatingActionButton.small(
                              heroTag: 'filter-date',
                              tooltip: 'Filtrar por período',
                              backgroundColor: FolksColors.purple,
                              foregroundColor: FolksColors.white,
                              shape: const CircleBorder(),
                              onPressed: _pickDateRange,
                              child: const Icon(Icons.calendar_today, size: 20),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: 49,
                            height: 49,
                            child: FloatingActionButton.small(
                              heroTag: 'new-task',
                              tooltip: 'Nova tarefa',
                              backgroundColor: FolksColors.gold,
                              foregroundColor: FolksColors.white,
                              shape: const CircleBorder(),
                              onPressed: _create,
                              child: const Icon(Icons.add, size: 28),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const FolksNavigation(selectedRoute: '/kanban'),
            ],
          ),
        ),
      ),
    ),
  );
}
