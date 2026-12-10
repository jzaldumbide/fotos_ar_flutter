import 'package:material_ui/material_ui.dart';

import '../models/ar_object.dart';

/// Horizontal scrollable AR object catalog. Tapping any item adds it into the live scene.
class ArCatalogBar extends StatelessWidget {
  const ArCatalogBar({
    super.key,
    required this.onAddObject,
    this.activeTypes = const {},
  });

  final ValueChanged<ArObjectType> onAddObject;
  final Set<ArObjectType> activeTypes;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 78,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: ArObjectType.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final type = ArObjectType.values[index];
          final isActive = activeTypes.contains(type);

          return InkWell(
            onTap: () => onAddObject(type),
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 76,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: isActive
                    ? type.accentColor.withValues(alpha: 0.22)
                    : Colors.black.withValues(alpha: 0.56),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isActive
                      ? type.accentColor
                      : Colors.white.withValues(alpha: 0.2),
                  width: isActive ? 2 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    type.icon,
                    size: 24,
                    color: isActive ? type.accentColor : Colors.white,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    type.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                      color: isActive ? type.accentColor : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
