import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/board_element.dart';
import '../providers/board_provider.dart';
import '../utils/color_utils.dart';
import '../utils/link_utils.dart';
import 'link_preview.dart';

class PropertiesPanel extends StatelessWidget {
  final BoardProvider provider;

  const PropertiesPanel({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final elements = provider.selectedElements;
    return Container(
      width: 280,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(left: BorderSide(color: Color(0xFFE4E7EF))),
      ),
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Свойства',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Закрыть панель',
                icon: const Icon(Icons.close, size: 18),
                onPressed: provider.closeProperties,
              ),
            ],
          ),
          const Divider(),
          if (elements.isNotEmpty) ...<Widget>[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: provider.deleteSelected,
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: Text(elements.length > 1 ? 'Удалить (${elements.length})' : 'Удалить'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFD32F2F),
                  side: const BorderSide(color: Color(0xFFEF9A9A)),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (elements.isEmpty)
            _boardSettings(context)
          else if (elements.length == 1)
            _singleElement(context, elements.first)
          else
            _multiElement(context, elements),
        ],
      ),
    );
  }

  Widget _boardSettings(BuildContext context) {
    final settings = provider.board!.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('Доска', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        const Text('Фон', style: TextStyle(fontSize: 12, color: Colors.black54)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          children: <Color>[
            Colors.white,
            const Color(0xFFF4F5F9),
            const Color(0xFFE8EEF7),
            const Color(0xFF20242E),
          ].map((c) {
            return GestureDetector(
              onTap: () => provider.setBackground(c),
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: c,
                  border: Border.all(
                    color: settings.background == colorToInt(c)
                        ? const Color(0xFF4262F5)
                        : const Color(0xFFD8DCE6),
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Сетка', style: TextStyle(fontSize: 13)),
          value: settings.showGrid,
          onChanged: provider.setShowGrid,
        ),
        const SizedBox(height: 16),
        const Text(
          'Выберите элемент на доске, чтобы изменить его свойства.',
          style: TextStyle(fontSize: 12, color: Colors.black45),
        ),
      ],
    );
  }

  Widget _singleElement(BuildContext context, BoardElement e) {
    final link = firstLink(_textOf(e));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(Icons.widgets_outlined, size: 18, color: Colors.black54),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                describeElement(e),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _numberRow(
          'X',
          e.x,
          (v) => provider.mutateSelected((el) => el.x = v),
          fieldKey: 'x-${e.id}',
        ),
        const SizedBox(height: 6),
        _numberRow(
          'Y',
          e.y,
          (v) => provider.mutateSelected((el) => el.y = v),
          fieldKey: 'y-${e.id}',
        ),
        const SizedBox(height: 6),
        _numberRow(
          'Ширина',
          e.width,
          (v) => provider.mutateSelected((el) => el.width = v < 1 ? 1 : v),
          fieldKey: 'w-${e.id}',
        ),
        const SizedBox(height: 6),
        _numberRow(
          'Высота',
          e.height,
          (v) => provider.mutateSelected((el) => el.height = v < 1 ? 1 : v),
          fieldKey: 'h-${e.id}',
        ),

        if (e is StickyElement || e is ShapeElement || e is TextElement) ...<Widget>[
          const SizedBox(height: 14),
          Text(
            e is TextElement ? 'Цвет текста' : 'Цвет заливки',
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 6),
          _palette(
            current: _fillColor(e),
            onPick: (c) => provider.mutateSelected((el) => _setFill(el, colorToInt(c))),
          ),
        ],

        if (e is ShapeElement) ...<Widget>[
          const SizedBox(height: 12),
          const Text('Цвет линии', style: TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 6),
          _palette(
            palette: kLinePalette,
            current: _strokeColor(e),
            onPick: (c) => provider.mutateSelected((el) => _setStroke(el, colorToInt(c))),
          ),
        ],

        if (e is LineElement) ...<Widget>[
          const SizedBox(height: 12),
          const Text('Цвет стрелки', style: TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 6),
          _palette(
            palette: kLinePalette,
            current: intToColor(e.color),
            onPick: (c) => provider.mutateSelected((el) {
              if (el is LineElement) el.color = colorToInt(c);
            }),
          ),
        ],

        if (e is FrameElement) ...<Widget>[
          const SizedBox(height: 12),
          const Text('Цвет линии', style: TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 6),
          _palette(
            palette: kLinePalette,
            current: intToColor(e.color),
            onPick: (c) => provider.mutateSelected((el) {
              if (el is FrameElement) el.color = colorToInt(c);
            }),
          ),
        ],

        if (e is StickyElement || e is TextElement || e is ShapeElement) ...<Widget>[
          const SizedBox(height: 14),
          const Text('Текст', style: TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 6),
          TextFormField(
            key: ValueKey<String>('text-${e.id}'),
            initialValue: _textOf(e),
            maxLines: 3,
            onChanged: (text) => provider.mutateSelected((el) => _setText(el, text)),
            decoration: const InputDecoration(hintText: 'Введите текст'),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _textOf(e).trim().isEmpty
                  ? null
                  : () => _copyText(context, _textOf(e)),
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Копировать текст'),
            ),
          ),
          if (link != null) ...<Widget>[
            const SizedBox(height: 10),
            LinkPreview(link: link),
          ],
          const SizedBox(height: 10),
          _numberRow(
            'Размер шрифта',
            _fontSize(e),
            (v) => provider.mutateSelected((el) => _setFontSize(el, v < 6 ? 6 : v)),
            fieldKey: 'fs-${e.id}',
          ),
        ],

        if (e is StickyElement || e is TextElement || e is ShapeElement) ...<Widget>[
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Жирный шрифт', style: TextStyle(fontSize: 13)),
            value: _isBold(e),
            onChanged: (v) => provider.mutateSelected((el) => _setBold(el, v)),
          ),
        ],
        if (e is LineElement) ...<Widget>[
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Стрелка на конце', style: TextStyle(fontSize: 13)),
            value: e.endArrow,
            onChanged: (v) => provider.mutateSelected((el) {
              if (el is LineElement) el.endArrow = v;
            }),
          ),
        ],

        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            const Text('Прозрачность', style: TextStyle(fontSize: 12)),
            Text('${(e.opacity * 100).round()}%', style: const TextStyle(fontSize: 12)),
          ],
        ),
        Slider(
          min: 0.1,
          max: 1,
          value: e.opacity.clamp(0.1, 1.0).toDouble(),
          onChanged: (v) => provider.mutateSelected((el) => el.opacity = v),
        ),
        const Divider(),
        _actionRow(e),
      ],
    );
  }

  Widget _multiElement(BuildContext context, List<BoardElement> elements) {
    final text = elements
        .map(_textOf)
        .where((t) => t.trim().isNotEmpty)
        .join('\n\n');
    LinkInfo? link;
    for (final e in elements) {
      final found = firstLink(_textOf(e));
      if (found != null) {
        link = found;
        break;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Выбрано элементов: ${elements.length}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            if (text.isNotEmpty)
              _actionChip(Icons.copy_rounded, 'Копировать текст', () => _copyText(context, text)),
            _actionChip(Icons.group_work_outlined, 'Группировать', provider.groupSelected),
            _actionChip(Icons.group_off_outlined, 'Разгруппировать', provider.ungroupSelected),
            _actionChip(Icons.copy_all_outlined, 'Дублировать', provider.duplicateSelected),
            _actionChip(Icons.delete_outline, 'Удалить', provider.deleteSelected),
          ],
        ),
        if (link != null) ...<Widget>[
          const SizedBox(height: 12),
          LinkPreview(link: link),
        ],
        const SizedBox(height: 16),
        _reorderButtons(),
        const SizedBox(height: 12),
        const Text(
          'Перетаскивайте элементы на доске, чтобы перемещать всю группу.',
          style: TextStyle(fontSize: 12, color: Colors.black45),
        ),
      ],
    );
  }

  Widget _actionRow(BoardElement e) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: <Widget>[
        _actionChip(Icons.copy_all_outlined, 'Копия', provider.duplicateSelected),
        _actionChip(Icons.delete_outline, 'Удалить', provider.deleteSelected),
        _actionChip(
          e.locked ? Icons.lock : Icons.lock_open,
          e.locked ? 'Разблокировать' : 'Заблокировать',
          () => provider.mutateSelected((el) => el.locked = !el.locked),
        ),
        _actionChip(
          e.visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          e.visible ? 'Скрыть' : 'Показать',
          () => provider.mutateSelected((el) => el.visible = !el.visible),
        ),
      ],
    );
  }

  Widget _reorderButtons() {
    return Row(
      children: <Widget>[
        _miniButton(Icons.vertical_align_top, 'Вперёд', () => provider.reorderSelected(ReorderDirection.front)),
        _miniButton(Icons.arrow_upward, '+1', () => provider.reorderSelected(ReorderDirection.forward)),
        _miniButton(Icons.arrow_downward, '-1', () => provider.reorderSelected(ReorderDirection.backward)),
        _miniButton(Icons.vertical_align_bottom, 'Назад', () => provider.reorderSelected(ReorderDirection.back)),
      ],
    );
  }

  Widget _miniButton(IconData icon, String label, VoidCallback onTap) => Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE4E7EF)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: <Widget>[
                Icon(icon, size: 16),
                Text(label, style: const TextStyle(fontSize: 9)),
              ],
            ),
          ),
        ),
      );

  Widget _actionChip(IconData icon, String label, VoidCallback onTap) => ActionChip(
        avatar: Icon(icon, size: 16),
        label: Text(label, style: const TextStyle(fontSize: 11)),
        onPressed: onTap,
        visualDensity: VisualDensity.compact,
      );

  Widget _numberRow(
    String label,
    double value,
    ValueChanged<double> onChanged, {
    required String fieldKey,
  }) {
    return Row(
      children: <Widget>[
        SizedBox(width: 86, child: Text(label, style: const TextStyle(fontSize: 12))),
        SizedBox(
          width: 90,
          child: TextFormField(
            key: ValueKey<String>(fieldKey),
            initialValue: value.round().toString(),
            keyboardType: TextInputType.number,
            onFieldSubmitted: (v) {
              final parsed = double.tryParse(v);
              if (parsed != null) onChanged(parsed);
            },
            decoration: const InputDecoration(isDense: true),
          ),
        ),
      ],
    );
  }

  Widget _palette({
    required Color current,
    required ValueChanged<Color> onPick,
    List<Color> palette = kPalette,
  }) {
    return Wrap(
      spacing: 4,
      children: palette
          .map(
            (c) => GestureDetector(
              onTap: () => onPick(c),
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: c == current ? const Color(0xFF4262F5) : const Color(0xFFD8DCE6),
                    width: c == current ? 3 : 1,
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Color _fillColor(BoardElement e) {
    if (e is StickyElement) return intToColor(e.color);
    if (e is ShapeElement) return intToColor(e.fillColor);
    if (e is TextElement) return intToColor(e.color);
    if (e is LineElement) return intToColor(e.color);
    if (e is FrameElement) return intToColor(e.color);
    return Colors.grey;
  }

  Color _strokeColor(BoardElement e) {
    if (e is ShapeElement) return intToColor(e.strokeColor);
    if (e is LineElement) return intToColor(e.color);
    if (e is FrameElement) return intToColor(e.color);
    return Colors.black;
  }

  String _textOf(BoardElement e) => elementText(e);

  Future<void> _copyText(BuildContext context, String text) async {
    if (text.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Текст скопирован'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  double _fontSize(BoardElement e) {
    if (e is StickyElement) return e.fontSize;
    if (e is TextElement) return e.fontSize;
    if (e is ShapeElement) return e.fontSize;
    return 16;
  }

  bool _isBold(BoardElement e) {
    if (e is StickyElement) return e.bold;
    if (e is TextElement) return e.bold;
    if (e is ShapeElement) return e.bold;
    return false;
  }

  void _setBold(BoardElement e, bool value) {
    if (e is StickyElement) e.bold = value;
    if (e is TextElement) e.bold = value;
    if (e is ShapeElement) e.bold = value;
  }

  void _setFill(BoardElement e, int color) {
    if (e is StickyElement) e.color = color;
    if (e is ShapeElement) e.fillColor = color;
    if (e is TextElement) e.color = color;
    if (e is LineElement) e.color = color;
    if (e is FrameElement) e.color = color;
  }

  void _setStroke(BoardElement e, int color) {
    if (e is ShapeElement) e.strokeColor = color;
    if (e is LineElement) e.color = color;
    if (e is FrameElement) e.color = color;
  }

  void _setText(BoardElement e, String text) {
    if (e is StickyElement) e.text = text;
    if (e is TextElement) e.text = text;
    if (e is ShapeElement) e.text = text;
  }

  void _setFontSize(BoardElement e, double size) {
    if (e is StickyElement) e.fontSize = size;
    if (e is TextElement) e.fontSize = size;
    if (e is ShapeElement) e.fontSize = size;
  }
}
