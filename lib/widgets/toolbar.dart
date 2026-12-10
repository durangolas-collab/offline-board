import 'package:flutter/material.dart';

import '../models/enums.dart';
import '../providers/board_provider.dart';
import '../utils/color_utils.dart';

class BoardToolbar extends StatelessWidget {
  final BoardProvider provider;

  const BoardToolbar({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE4E7EF))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: <Widget>[
            _toolButton(BoardTool.select),
            _toolButton(BoardTool.pan),
            const _Divider(),
            _toolButton(BoardTool.sticky),
            _shapeButton(),
            _toolButton(BoardTool.text),
            _toolButton(BoardTool.connector),
            _toolButton(BoardTool.frame),
            _toolButton(BoardTool.comment),
            _toolButton(BoardTool.image),
            const _Divider(),
            _colorPicker(),
            const _Divider(),
            _strokeColorPicker(),
            const _Divider(),
            _toggle(
              icon: Icons.linear_scale_rounded,
              label: 'Стрелка',
              value: provider.connectorArrow,
              onChanged: provider.setConnectorArrow,
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolButton(BoardTool tool) {
    final active = provider.tool == tool ||
        (tool == BoardTool.shape && provider.tool == BoardTool.shape);
    return _IconButton(
      icon: tool.icon,
      label: tool.label,
      active: active,
      onTap: () => provider.setTool(tool),
    );
  }

  Widget _shapeButton() {
    return PopupMenuButton<ShapeKind>(
      tooltip: 'Фигура: ${provider.shapeKind.label}',
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: provider.setShapeKind,
      itemBuilder: (context) => ShapeKind.values
          .map(
            (kind) => PopupMenuItem<ShapeKind>(
              value: kind,
              child: Row(
                children: <Widget>[
                  Icon(kind.icon, size: 18),
                  const SizedBox(width: 10),
                  Text(kind.label),
                ],
              ),
            ),
          )
          .toList(),
      child: Container(
        width: 48,
        height: 48,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: provider.tool == BoardTool.shape ? const Color(0xFFE7EBFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(provider.shapeKind.icon,
                color: provider.tool == BoardTool.shape
                    ? const Color(0xFF4262F5)
                    : Colors.black87),
            Text(
              provider.shapeKind.label.substring(0, 4),
              style: const TextStyle(fontSize: 8),
            ),
          ],
        ),
      ),
    );
  }

  Widget _colorPicker() {
    return Row(
      children: kPalette
          .map(
            (color) => GestureDetector(
              onTap: () => provider.setActiveColor(color),
              child: Container(
                width: 22,
                height: 22,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: provider.activeColor == color
                        ? const Color(0xFF4262F5)
                        : const Color(0xFFD8DCE6),
                    width: provider.activeColor == color ? 3 : 1,
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _strokeColorPicker() {
    return PopupMenuButton<Color>(
      tooltip: 'Цвет стрелки и линий',
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: provider.setStrokeColor,
      itemBuilder: (context) => kLinePalette
          .map(
            (color) => PopupMenuItem<Color>(
              value: color,
              child: Row(
                children: <Widget>[
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: provider.strokeColor == color
                            ? const Color(0xFF4262F5)
                            : const Color(0xFFD8DCE6),
                        width: provider.strokeColor == color ? 3 : 1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(_lineColorName(color)),
                ],
              ),
            ),
          )
          .toList(),
      child: Container(
        width: 48,
        height: 48,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Stack(
              alignment: Alignment.center,
              children: <Widget>[
                const Icon(Icons.linear_scale_rounded, size: 21),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: provider.strokeColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 1),
            const Text(
              'Цвет линии',
              style: TextStyle(fontSize: 7.5, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  String _lineColorName(Color color) {
    return switch (color.toARGB32()) {
      0xFF2B2E3A => 'Графит',
      0xFFE53935 => 'Красный',
      0xFF1E88E5 => 'Синий',
      0xFF43A047 => 'Зелёный',
      0xFFFB8C00 => 'Оранжевый',
      0xFF8E24AA => 'Фиолетовый',
      0xFF6D4C41 => 'Коричневый',
      0xFF9E9E9E => 'Серый',
      _ => 'Цвет',
    };
  }

  Widget _toggle({
    required IconData icon,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return _IconButton(
      icon: icon,
      label: label,
      active: value,
      onTap: () => onChanged(!value),
    );
  }
}

class _IconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _IconButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 48,
        height: 48,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFE7EBFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 21, color: active ? const Color(0xFF4262F5) : Colors.black87),
            const SizedBox(height: 1),
            Text(
              label,
              style: TextStyle(
                fontSize: 8.5,
                color: active ? const Color(0xFF4262F5) : Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 34,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: const Color(0xFFE4E7EF),
      );
}
