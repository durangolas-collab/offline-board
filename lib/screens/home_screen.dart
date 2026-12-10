import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../app_version.dart';
import '../models/board.dart';
import '../services/board_file.dart';
import '../widgets/version_badge.dart';
import 'board_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Board> _boards = <Board>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final boards = await BoardFile.loadAllFromAppStorage();
    if (!mounted) return;
    setState(() {
      _boards = boards;
      _loading = false;
    });
  }

  Future<void> _createBoard() async {
    final controller = TextEditingController(text: 'Новая доска');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Новая доска'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Название'),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Создать'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    final board = Board(id: const Uuid().v4(), name: name.trim());
    await BoardFile.saveToAppStorage(board);
    await _openBoard(board);
  }

  Future<void> _importBoard() async {
    try {
      final board = await BoardFile.pickAndImport();
      if (board == null) return;
      await BoardFile.saveToAppStorage(board);
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Доска «${board.name}» импортирована')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось импортировать файл: $e')),
      );
    }
  }

  Future<void> _openBoard(Board board) async {
    await Navigator.pushNamed(context, BoardScreen.routeName, arguments: board);
    await _reload();
  }

  Future<void> _renameBoard(Board board) async {
    final controller = TextEditingController(text: board.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Переименовать'),
        content: TextField(controller: controller, autofocus: true),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('ОК')),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    board.name = name.trim();
    board.touch();
    await BoardFile.saveToAppStorage(board);
    await _reload();
  }

  Future<void> _deleteBoard(Board board) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить доску?'),
        content: Text('«${board.name}» будет удалена с этого устройства.'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await BoardFile.deleteFromAppStorage(board.id);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Offline Board'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Импорт файла',
            icon: const Icon(Icons.file_open_outlined),
            onPressed: _importBoard,
          ),
          IconButton(
            tooltip: 'О программе',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showAboutDialog(
              context: context,
              applicationName: 'Offline Board',
              applicationVersion: appVersionLabel,
              children: const <Widget>[
                Text(
                  'Офлайн-доска в стиле Miro. Работает без интернета. '
                  'Переносите доски между Android и Windows файлами .oboard.',
                ),
              ],
            ),
          ),
        ],
      ),
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _boards.isEmpty
                    ? _emptyState()
                    : GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 260,
                          mainAxisExtent: 170,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                        ),
                        itemCount: _boards.length,
                        itemBuilder: (context, index) {
                          final board = _boards[index];
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => _openBoard(board),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE7EBFF),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(Icons.dashboard_outlined, color: Color(0xFF4262F5)),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      board.name,
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${board.elements.length} элементов · ${DateFormat('dd.MM.yyyy HH:mm').format(board.updatedAt.toLocal())}',
                                      style: const TextStyle(fontSize: 11, color: Colors.black54),
                                    ),
                                    const Spacer(),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: <Widget>[
                                        IconButton(
                                          tooltip: 'Переименовать',
                                          icon: const Icon(Icons.edit_outlined, size: 18),
                                          onPressed: () => _renameBoard(board),
                                        ),
                                        IconButton(
                                          tooltip: 'Экспорт файлом',
                                          icon: const Icon(Icons.ios_share_outlined, size: 18),
                                          onPressed: () async {
                                            try {
                                              await BoardFile.export(board);
                                            } catch (e) {
                                              if (!mounted) return;
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text('Ошибка экспорта: $e')),
                                              );
                                            }
                                          },
                                        ),
                                        IconButton(
                                          tooltip: 'Удалить',
                                          icon: const Icon(Icons.delete_outline, size: 18),
                                          onPressed: () => _deleteBoard(board),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          const Positioned(
            left: 12,
            bottom: 12,
            child: VersionBadge(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createBoard,
        icon: const Icon(Icons.add),
        label: const Text('Новая доска'),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.dashboard_customize_outlined, size: 72, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text(
              'Пока нет досок',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              'Создайте доску или импортируйте файл .oboard\nс другого устройства.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _createBoard,
              icon: const Icon(Icons.add),
              label: const Text('Создать доску'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _importBoard,
              icon: const Icon(Icons.file_open_outlined),
              label: const Text('Импортировать файл'),
            ),
          ],
        ),
      ),
    );
  }
}
