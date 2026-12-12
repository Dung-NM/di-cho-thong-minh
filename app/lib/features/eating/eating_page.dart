import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/eating.dart';
import '../../data/home_store.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/inputs.dart';
import '../../ui/panels.dart';
import '../../ui/tokens.dart';
import 'avoid_foods_page.dart';

/// Dị ứng, chế độ ăn, món không ăn và ý thích của tôi. Trả về true khi đã lưu.
class EatingPage extends StatefulWidget {
  const EatingPage({super.key, required this.store, required this.me});

  final HomeStore store;
  final Eater me;

  @override
  State<EatingPage> createState() => _EatingPageState();
}

class _EatingPageState extends State<EatingPage> with FormSubmit {
  late final _allergies = {...widget.me.allergies};
  late Diet? _diet = widget.me.diet;
  late Set<int> _avoid = widget.me.avoid;
  late final _taste = TextEditingController(text: widget.me.taste);
  final _scroll = ScrollController();

  @override
  void dispose() {
    _taste.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await submit({'taste': null}, () async {
      await widget.store.saveEating((allergies: _allergies, diet: _diet, avoid: _avoid, taste: _taste.text.trim()));
      close(true);
    });
    if (mounted && formError != null && _scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _choose() async {
    final chosen = await Navigator.of(context).push<Set<int>>(MaterialPageRoute(builder: (_) => AvoidFoodsPage(store: widget.store, selected: _avoid)));
    if (chosen != null && mounted) setState(() => _avoid = chosen);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = widget.store.fridge!.catalog;
    return FormPage(
      title: 'Ăn uống của tôi',
      controller: _scroll,
      action: PrimaryButton('Lưu', busy: busy, onPressed: _save),
      children: [
        ...formErrorBox,
        Text('App tránh những món này khi gợi ý và cảnh báo trong công thức. Người cùng nhà cũng xem được để tránh khi nấu.', style: AppText.body.copyWith(color: AppColors.muted)),
        const SizedBox(height: 16),
        ChoiceGroup<Allergen>.many(
          label: 'Dị ứng',
          options: {for (final a in Allergen.values) a: a.label},
          selected: _allergies,
          onChanged: (a) => setState(() => _allergies.contains(a) ? _allergies.remove(a) : _allergies.add(a)),
        ),
        if (_allergies.isNotEmpty) ...[
          const SizedBox(height: 10),
          const NoteBox(icon: LucideIcons.triangleAlert, text: 'App nhận ra qua tên món nên có thể sót. Bạn vẫn cần đọc nhãn và hỏi người nấu.'),
        ],
        const SizedBox(height: 16),
        ChoiceGroup<Diet?>.many(label: 'Chế độ ăn', options: {null: 'Ăn bình thường', for (final d in Diet.values) d: d.label}, selected: {_diet}, onChanged: (d) => setState(() => _diet = d)),
        const SizedBox(height: 16),
        Text('Món không ăn', style: AppText.label),
        const SizedBox(height: 8),
        if (_avoid.isNotEmpty) ...[
          Panel(
            children: [
              for (final id in _avoid)
                ListRow(
                  title: catalog.foodOf(id).name,
                  trailing: AppIconButton(icon: LucideIcons.x, label: 'Bỏ ${catalog.foodOf(id).name}', color: AppColors.muted, size: 20, onPressed: () => setState(() => _avoid = {..._avoid}..remove(id))),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        SecondaryButton(_avoid.isEmpty ? 'Chọn món không ăn' : 'Chọn thêm', icon: LucideIcons.plus, onPressed: _choose),
        const SizedBox(height: 16),
        LabeledField(
          label: 'Ý thích',
          hint: 'Ví dụ: ăn nhạt, thích món kho, ít dầu mỡ',
          helper: widget.store.hasAi ? 'Gửi cho ${widget.store.aiName} khi bạn nhờ gợi ý món, không kèm tên bạn.' : null,
          controller: _taste,
          error: errors['taste'],
          minLines: 2,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(200)],
          onChanged: (_) => clearError('taste'),
        ),
      ],
    );
  }
}
