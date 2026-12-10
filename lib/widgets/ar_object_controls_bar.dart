import 'package:material_ui/material_ui.dart';

import '../models/ar_object.dart';

/// Compact floating toolbar shown when an AR object is selected, allowing easy
/// scaling, rotation, custom label editing, and removal on both touch and desktop Web.
class ArObjectControlsBar extends StatelessWidget {
  const ArObjectControlsBar({
    super.key,
    required this.selected,
    required this.onScaleDown,
    required this.onScaleUp,
    required this.onRotateLeft,
    required this.onRotateRight,
    required this.onEditLabel,
    required this.onRemoveSelected,
    required this.onClearAll,
  });

  final PlacedArObject selected;
  final VoidCallback onScaleDown;
  final VoidCallback onScaleUp;
  final VoidCallback onRotateLeft;
  final VoidCallback onRotateRight;
  final VoidCallback? onEditLabel;
  final VoidCallback onRemoveSelected;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: selected.type.accentColor.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _MiniAction(
            icon: Icons.remove_circle_outline,
            tooltip: 'Reducir tamaño',
            onPressed: onScaleDown,
          ),
          _MiniAction(
            icon: Icons.add_circle_outline,
            tooltip: 'Aumentar tamaño',
            onPressed: onScaleUp,
          ),
          _MiniAction(
            icon: Icons.rotate_left,
            tooltip: 'Rotar izquierda',
            onPressed: onRotateLeft,
          ),
          _MiniAction(
            icon: Icons.rotate_right,
            tooltip: 'Rotar derecha',
            onPressed: onRotateRight,
          ),
          if (onEditLabel != null)
            _MiniAction(
              icon: Icons.text_fields,
              tooltip: 'Texto del objeto AR',
              onPressed: onEditLabel!,
            ),
          _MiniAction(
            icon: Icons.delete_outline,
            tooltip: 'Quitar objeto seleccionado',
            color: const Color(0xFFF87171),
            onPressed: onRemoveSelected,
          ),
          _MiniAction(
            icon: Icons.layers_clear_outlined,
            tooltip: 'Limpiar todos los objetos',
            color: Colors.white70,
            onPressed: onClearAll,
          ),
        ],
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color = Colors.white,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 20, color: color),
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
    );
  }
}
