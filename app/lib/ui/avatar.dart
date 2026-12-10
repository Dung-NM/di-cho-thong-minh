import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Chữ cái đầu của tên trong một hình tròn.
class Avatar extends StatelessWidget {
  const Avatar(this.name, this.color, {super.key});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: 20,
      backgroundColor: color,
      child: Text(name.characters.first.toUpperCase(), textScaler: TextScaler.noScaling, style: AppText.section.copyWith(fontSize: 16)),
    ),
  );
}
