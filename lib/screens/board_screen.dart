import 'package:flutter/material.dart';

import '../models/board.dart';
import '../providers/board_provider.dart';
import '../services/board_file.dart';
import '../widgets/board_canvas.dart';
import '../widgets/comments_panel.dart';
import '../widgets/layers_panel.dart';
import '../widgets/properties_panel.dart';
import '../widgets/toolbar.dart';

class BoardScreen extends StatefulWidget {
  static const String routeName = '/board';

  const BoardScreen({super.key});

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  late BoardProvider _provider;
  bool _initialized = false;
  final GlobalKey<BoardCanvasState> _canvasKey = GlobalKey<BoardCanvasState>();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    final board = args is Board ? args : Board(id: 'draft', name: 'Доска');
    _provider = BoardProvider()..openBoard(board);
  }

  @override
  void dispose() {
    if (_initialized) {
      _provider.save();
      _provider.dispose();
    }
    super.dispose();
  }

  Future<void> _rename() async {
    final controller = TextEditingController(text: _provider.board?.name ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Название доски'),
        content: TextField(controller: controller, autofocus: true),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('ОК')),
        ],
      ),
    );
    if (name != null) _provider.renameBoard(name);
  }

  Future<void> _export() async {
    final board = _provider.board;
    if (board == null) return;
    await _provider.save();
    try {
      await BoardFile.export(board);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Файл доски сохранён')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка экспорта: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _provider.save();
      },
      child: AnimatedBuilder(
        animation: _provider,
        builder: (context, _) {
          return Scaffold(
            appBar: AppBar(
              title: InkWell(
                onTap: _rename,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _provider.board?.name ?? 'Доска',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      _provider.isSaved ? 'Сохранено' : 'Сохранение…',
                      style: TextStyle(
                        fontSize: 10,
                        color: _provider.isSaved ? Colors.green : Colors.orange,
                      ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                IconButton(
                  tooltip: 'Отменить (Ctrl+Z)',
                  icon: const Icon(Icons.undo_rounded),
                  onPressed: _provider.canUndo ? _provider.undo : null,
                ),
                IconButton(
                  tooltip: 'Повторить (Ctrl+Y)',
                  icon: const Icon(Icons.redo_rounded),
                  onPressed: _provider.canRedo ? _provider.redo : null,
                ),
                const VerticalDivider(width: 12),
                IconButton(
                  tooltip: 'Слои',
                  icon: const Icon(Icons.layers_outlined),
                  color: _provider.showLayers ? const Color(0xFF4262F5) : null,
                  onPressed: _provider.toggleLayers,
                ),
                IconButton(
                  tooltip: 'Комментарии',
                  icon: const Icon(Icons.comment_outlined),
                  color: _provider.showComments ? const Color(0xFF4262F5) : null,
                  onPressed: _provider.toggleComments,
                ),
                IconButton(
                  tooltip: 'Вписать в экран',
                  icon: const Icon(Icons.fit_screen_outlined),
                  onPressed: () => _canvasKey.currentState?.fitToContent(),
                ),
                const VerticalDivider(width: 12),
                IconButton(
                  tooltip: 'Экспорт файлом',
                  icon: const Icon(Icons.ios_share_outlined),
                  onPressed: _export,
                ),
              ],
            ),
            body: Column(
              children: <Widget>[
                Expanded(
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Stack(
                          children: <Widget>[
                            BoardCanvas(
                              key: _canvasKey,
                              provider: _provider,
                              onOpenComments: _provider.toggleComments,
                            ),
                            Positioned(
                              right: 12,
                              bottom: 12,
                              child: _ZoomControls(
                                onZoomIn: () => _canvasKey.currentState?.zoomIn(),
                                onZoomOut: () => _canvasKey.currentState?.zoomOut(),
                                onReset: () => _canvasKey.currentState?.resetZoom(),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_provider.showLayers) LayersPanel(provider: _provider),
                      if (_provider.showComments) CommentsPanel(provider: _provider),
                      if (!_provider.showLayers && !_provider.showComments)
                        PropertiesPanel(provider: _provider),
                    ],
                  ),
                ),
                BoardToolbar(provider: _provider),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ZoomControls extends StatelessWidget {
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onReset;

  const _ZoomControls({
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE4E7EF)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(icon: const Icon(Icons.add, size: 18), onPressed: onZoomIn),
          IconButton(icon: const Icon(Icons.remove, size: 18), onPressed: onZoomOut),
          IconButton(icon: const Icon(Icons.filter_center_focus, size: 18), onPressed: onReset),
        ],
      ),
    );
  }
}
