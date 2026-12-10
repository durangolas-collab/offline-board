import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/board.dart';
import '../models/board_element.dart';
import '../providers/board_provider.dart';
import '../services/board_file.dart';
import '../utils/link_utils.dart';
import '../widgets/board_canvas.dart';
import '../widgets/comments_panel.dart';
import '../widgets/layers_panel.dart';
import '../widgets/properties_panel.dart';
import '../widgets/toolbar.dart';
import '../widgets/version_badge.dart';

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
    // На телефонах панель свойств скрыта и открывается поверх холста,
    // на планшетах и десктопе — пристыкована справа.
    _provider.setPropertiesVisible(
      MediaQuery.sizeOf(context).shortestSide >= 600,
    );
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

  String get _selectedText => _provider.selectedElements
      .map(elementText)
      .where((text) => text.trim().isNotEmpty)
      .join('\n\n');

  Future<void> _copySelectedText() async {
    final text = _selectedText;
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Текст скопирован'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  LinkInfo? get _selectedLink {
    for (final element in _provider.selectedElements) {
      final link = firstLink(elementText(element));
      if (link != null) return link;
    }
    return null;
  }

  Future<void> _openSelectedLink() async {
    final link = _selectedLink;
    if (link == null) return;
    final opened = await openExternalLink(link.url);
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Не удалось открыть ссылку')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).shortestSide >= 600;
    return PopScope<Object?>(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _provider.save();
      },
      child: AnimatedBuilder(
        animation: _provider,
        builder: (context, _) {
          final showProps = _provider.showProperties &&
              !_provider.showLayers &&
              !_provider.showComments;
          final hasPanel =
              _provider.showLayers || _provider.showComments || showProps;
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
                if (_provider.selectedIds.isNotEmpty)
                  IconButton(
                    tooltip: 'Удалить выбранное',
                    icon: const Icon(Icons.delete_outline_rounded),
                    color: const Color(0xFFD32F2F),
                    onPressed: _provider.deleteSelected,
                  ),
                if (_selectedLink != null)
                  IconButton(
                    tooltip: 'Открыть ссылку',
                    icon: const Icon(Icons.open_in_new_rounded),
                    onPressed: _openSelectedLink,
                  ),
                if (isWide) ...<Widget>[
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
                    tooltip: 'Свойства',
                    icon: const Icon(Icons.tune_rounded),
                    color: _provider.showProperties ? const Color(0xFF4262F5) : null,
                    onPressed: _provider.toggleProperties,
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
                ] else
                  PopupMenuButton<String>(
                    tooltip: 'Ещё',
                    icon: const Icon(Icons.more_vert),
                    onSelected: (value) {
                      switch (value) {
                        case 'copy_text':
                          _copySelectedText();
                          break;
                        case 'open_link':
                          _openSelectedLink();
                          break;
                        case 'layers':
                          _provider.toggleLayers();
                          break;
                        case 'comments':
                          _provider.toggleComments();
                          break;
                        case 'properties':
                          _provider.toggleProperties();
                          break;
                        case 'fit':
                          _canvasKey.currentState?.fitToContent();
                          break;
                        case 'export':
                          _export();
                          break;
                      }
                    },
                    itemBuilder: (ctx) => <PopupMenuEntry<String>>[
                      if (_selectedText.isNotEmpty) ...<PopupMenuEntry<String>>[
                        const PopupMenuItem<String>(
                          value: 'copy_text',
                          child: Text('Копировать текст'),
                        ),
                        const PopupMenuDivider(),
                      ],
                      if (_selectedLink != null) ...<PopupMenuEntry<String>>[
                        const PopupMenuItem<String>(
                          value: 'open_link',
                          child: Text('Открыть ссылку'),
                        ),
                        const PopupMenuDivider(),
                      ],
                      CheckedPopupMenuItem<String>(
                        value: 'layers',
                        checked: _provider.showLayers,
                        child: const Text('Слои'),
                      ),
                      CheckedPopupMenuItem<String>(
                        value: 'comments',
                        checked: _provider.showComments,
                        child: const Text('Комментарии'),
                      ),
                      CheckedPopupMenuItem<String>(
                        value: 'properties',
                        checked: _provider.showProperties,
                        child: const Text('Свойства'),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem<String>(
                        value: 'fit',
                        child: Text('Вписать в экран'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'export',
                        child: Text('Экспорт файлом'),
                      ),
                    ],
                  ),
              ],
            ),
            body: Column(
              children: <Widget>[
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final panelWidth =
                          (constraints.maxWidth * 0.92).clamp(240.0, 360.0).toDouble();
                      return Stack(
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Stack(
                                  children: <Widget>[
                                    BoardCanvas(
                                      key: _canvasKey,
                                      provider: _provider,
                                      onOpenComments: () =>
                                          _provider.setCommentsVisible(true),
                                    ),
                                    const Positioned(
                                      left: 12,
                                      bottom: 12,
                                      child: VersionBadge(),
                                    ),
                                    Positioned(
                                      right: 12,
                                      bottom: 12,
                                      child: _ZoomControls(
                                        onZoomIn: () =>
                                            _canvasKey.currentState?.zoomIn(),
                                        onZoomOut: () =>
                                            _canvasKey.currentState?.zoomOut(),
                                        onReset: () =>
                                            _canvasKey.currentState?.resetZoom(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isWide && _provider.showLayers)
                                LayersPanel(provider: _provider),
                              if (isWide && _provider.showComments)
                                CommentsPanel(provider: _provider),
                              if (isWide && showProps)
                                PropertiesPanel(provider: _provider),
                            ],
                          ),
                          if (!isWide && hasPanel) ...<Widget>[
                            Positioned.fill(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _provider.closePanels,
                                child: Container(
                                  color: const Color(0x40000000),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              right: 0,
                              bottom: 0,
                              child: Material(
                                elevation: 12,
                                child: SizedBox(
                                  width: panelWidth,
                                  child: _provider.showLayers
                                      ? LayersPanel(provider: _provider)
                                      : _provider.showComments
                                          ? CommentsPanel(provider: _provider)
                                          : PropertiesPanel(provider: _provider),
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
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
