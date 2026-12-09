import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/board.dart';
import '../providers/board_provider.dart';
import '../utils/color_utils.dart';

class CommentsPanel extends StatelessWidget {
  final BoardProvider provider;

  const CommentsPanel({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final List<BoardComment> comments =
        provider.board?.comments.reversed.toList() ?? <BoardComment>[];
    return Container(
      width: 300,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(left: BorderSide(color: Color(0xFFE4E7EF))),
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Комментарии (${comments.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: provider.toggleComments,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: comments.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'Комментариев нет.\nВыберите инструмент «Комментарий» и нажмите на доску.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.black45, fontSize: 12),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(10),
                    itemCount: comments.length,
                    itemBuilder: (context, index) {
                      final c = comments[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 12,
                            backgroundColor: intToColor(c.color),
                            child: Text(
                              c.author.isEmpty ? '?' : c.author[0],
                              style: const TextStyle(fontSize: 11, color: Colors.black87),
                            ),
                          ),
                          title: Text(
                            c.text,
                            style: TextStyle(
                              fontSize: 13,
                              decoration: c.resolved ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          subtitle: Text(
                            '${c.author} · ${DateFormat('dd.MM HH:mm').format(c.createdAt.toLocal())}',
                            style: const TextStyle(fontSize: 10),
                          ),
                          trailing: SizedBox(
                            width: 64,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                IconButton(
                                  icon: Icon(
                                    c.resolved ? Icons.replay : Icons.check_circle_outline,
                                    size: 16,
                                  ),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => provider.toggleComment(c.id),
                                ),
                                const SizedBox(width: 6),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 16),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => provider.deleteComment(c.id),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
