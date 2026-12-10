import 'package:flutter/material.dart';

import '../utils/link_utils.dart';

/// Карточка/чип ссылки с определением названия файла Google Диска.
class LinkPreview extends StatefulWidget {
  final LinkInfo link;
  final bool compact;

  const LinkPreview({
    super.key,
    required this.link,
    this.compact = false,
  });

  @override
  State<LinkPreview> createState() => _LinkPreviewState();
}

class _LinkPreviewState extends State<LinkPreview> {
  String? _title;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant LinkPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.link.url != widget.link.url) _resolve();
  }

  Future<void> _resolve() async {
    setState(() => _loading = true);
    final title = await LinkNameResolver.resolve(widget.link);
    if (!mounted) return;
    setState(() {
      _title = title;
      _loading = false;
    });
  }

  Future<void> _open() async {
    final opened = await openExternalLink(widget.link.url);
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Не удалось открыть ссылку')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = _title ?? widget.link.fallbackTitle;
    final icon = widget.link.isGoogleDrive
        ? Icons.add_to_drive_outlined
        : Icons.link_rounded;
    if (widget.compact) {
      return Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(10),
        color: Colors.white,
        child: InkWell(
          onTap: _open,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFD8DCE6)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 16, color: const Color(0xFF4262F5)),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (_loading)
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 1.6),
                  )
                else
                  const Icon(Icons.open_in_new, size: 14, color: Colors.black45),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FF),
        border: Border.all(color: const Color(0xFFD8DCE6)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 20, color: const Color(0xFF4262F5)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.link.url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: Colors.black45),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(8),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 1.8),
              ),
            )
          else
            IconButton(
              tooltip: 'Открыть ссылку',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.open_in_new, size: 18),
              onPressed: _open,
            ),
        ],
      ),
    );
  }
}
