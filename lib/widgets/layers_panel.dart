import 'package:flutter/material.dart';

import '../models/board_element.dart';
import '../models/enums.dart';
import '../providers/board_provider.dart';

class LayersPanel extends StatelessWidget {
  final BoardProvider provider;

  const LayersPanel({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final elements = provider.board?.sortedElements.reversed.toList() ?? <BoardElement>[];
    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(left: BorderSide(color: Color(0xFFE4E7EF))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 10),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Text('Слои', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: provider.toggleLayers,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: elements.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'На доске пока нет элементов',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.black45, fontSize: 12),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: elements.length,
                    itemBuilder: (context, index) {
                      final e = elements[index];
                      final selected = provider.selectedIds.contains(e.id);
                      return ListTile(
                        dense: true,
                        selected: selected,
                        selectedTileColor: const Color(0xFFE7EBFF),
                        leading: Icon(_iconFor(e), size: 18),
                        title: Text(
                          describeElement(e),
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          e.groupId != null ? 'группа' : 'слой ${elements.length - index}',
                          style: const TextStyle(fontSize: 10),
                        ),
                        onTap: () => provider.selectOnly(e.id),
                        trailing: SizedBox(
                          width: 80,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              IconButton(
                                icon: Icon(
                                  e.visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                  size: 16,
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => provider.setElementVisible(e.id, !e.visible),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                icon: Icon(
                                  e.locked ? Icons.lock_outline : Icons.lock_open_outlined,
                                  size: 16,
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => provider.setElementLocked(e.id, !e.locked),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: provider.groupSelected,
                    icon: const Icon(Icons.group_work_outlined, size: 15),
                    label: const Text('Группа', style: TextStyle(fontSize: 11)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: provider.ungroupSelected,
                    icon: const Icon(Icons.group_off_outlined, size: 15),
                    label: const Text('Разгрупп.', style: TextStyle(fontSize: 11)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(BoardElement e) => switch (e) {
        StickyElement() => Icons.sticky_note_2_outlined,
        ShapeElement() => Icons.shape_outline_rounded,
        TextElement() => Icons.text_fields_rounded,
        LineElement() => Icons.call_split_rounded,
        ImageElement() => Icons.image_outlined,
        FrameElement() => Icons.crop_free_rounded,
        _ => Icons.widgets_outlined,
      };
}
