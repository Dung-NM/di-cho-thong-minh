import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/inputs.dart';

/// Cách bảo quản, hiện khi người dùng mở món trong tủ.
class TipField extends StatelessWidget {
  const TipField(this.controller, {super.key, required this.onChanged, this.error, this.helper});

  final TextEditingController controller;
  final VoidCallback onChanged;
  final String? error, helper;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: 'Cách bảo quản (không bắt buộc)',
    controller: controller,
    helper: helper,
    error: error,
    minLines: 2,
    inputFormatters: [LengthLimitingTextInputFormatter(300)],
    textCapitalization: TextCapitalization.sentences,
    onChanged: (_) => onChanged(),
  );
}
