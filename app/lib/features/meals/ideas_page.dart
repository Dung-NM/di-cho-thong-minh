import 'package:flutter/services.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/eating.dart';
import '../../data/home_store.dart';
import '../../data/request_id.dart';
import '../../data/suggest.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/closing.dart';
import '../../ui/form.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/panels.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import '../eating/eaters_choice.dart';
import '../outcome.dart';
import 'dish_tile.dart';
import 'recipe_page.dart';
import 'recipe_view.dart';

/// "Hôm nay nấu gì": hỏi vài món từ đồ trong tủ. Trả về [Outcome] khi đã xếp hoặc đã nấu một món.
class IdeasPage extends StatefulWidget {
  const IdeasPage({super.key, required this.store, required this.today});

  final HomeStore store;
  final DateTime today;

  @override
  State<IdeasPage> createState() => _IdeasPageState();
}

class _IdeasPageState extends State<IdeasPage> with FormSubmit {
  final _wish = TextEditingController();
  late int _servings = widget.store.usualServings;
  late Set<int> _eaters = {for (final e in widget.store.eaters) e.userId};

  HomeStore get _store => widget.store;

  @override
  void dispose() {
    _wish.dispose();
    super.dispose();
  }

  Future<void> _ask() => submit({'wish': null}, () async {
    FocusManager.instance.primaryFocus?.unfocus();
    final ideas = await _store.askIdeas(wish: _wish.text.trim(), servings: _servings, eaters: EatersChoice.toSend(_store, _eaters));
    if (!mounted) return;
    if (ideas.list.isEmpty) {
      setState(() => formError = 'Chưa có món nào hợp với đồ trong tủ. Bạn cất thêm đồ vào tủ hoặc tạo thực đơn rồi đi chợ nhé.');
      return;
    }
    final done = await Navigator.of(context).push<Outcome>(MaterialPageRoute(builder: (_) => _ResultPage(store: _store, ideas: ideas, servings: _servings, today: widget.today)));
    if (done != null) close(done);
  });

  @override
  Widget build(BuildContext context) => FormPage(
    title: 'Hôm nay nấu gì',
    action: PrimaryButton('Gợi ý món', busy: busy, onPressed: _ask),
    children: [
      ...formErrorBox,
      if (_store.hasAi) ...[
        LabeledField(
          label: 'Bạn muốn ăn gì?',
          hint: 'Ví dụ: món nước, nấu nhanh. Bỏ trống cũng được.',
          controller: _wish,
          error: errors['wish'],
          minLines: 2,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(200)],
          onChanged: (_) => clearError('wish'),
        ),
        const SizedBox(height: 16),
      ] else ...[
        const NoteBox(icon: LucideIcons.info, tone: NoteTone.info, text: 'AI chưa bật trên máy chủ này. App vẫn gợi ý được từ các công thức đang có.'),
        const SizedBox(height: 16),
      ],
      EatersChoice(store: _store, selected: _eaters, onChanged: (v) => setState(() => _eaters = v)),
      PeopleLine(label: 'Nấu cho', value: _servings, onChanged: (n) => setState(() => _servings = n)),
      const SizedBox(height: 16),
      Text(
        busy && _store.hasAi
            ? 'AI đang chọn món, bạn chờ một lát nhé.'
            : _store.hasAi
            ? 'App gửi cho ${_store.aiName} tên đồ trong tủ, điều cần tránh, ý thích và câu bạn viết. Không gửi tên hay email của ai.'
            : 'Ưu tiên món đủ đồ và món dùng đồ sắp hết hạn.',
        style: AppText.small,
      ),
    ],
  );
}

class _ResultPage extends StatelessWidget {
  const _ResultPage({required this.store, required this.ideas, required this.servings, required this.today});

  final HomeStore store;
  final Ideas ideas;
  final int servings;
  final DateTime today;

  Future<void> _open(BuildContext context, Idea idea) async {
    final done = await Navigator.of(context).push<Outcome>(
      MaterialPageRoute(
        builder: (_) => idea.dish == null ? RecipePage(store: store, recipeId: idea.recipeId!, today: today, servings: servings) : _NewDishPage(store: store, idea: idea, today: today),
      ),
    );
    if (done != null && context.mounted) Navigator.of(context).pop(done);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => ActionPage(
      header: PageHeader('Gợi ý cho hôm nay', subtitle: 'Nấu cho $servings người'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          if (!ideas.byAi && ideas.reason != 'off') ...[
            NoteBox(icon: LucideIcons.info, text: switch (ideas.reason) {
              'limit' => 'Nhà mình đã hỏi AI nhiều lần trong một giờ qua. Đây là các món app tự xếp.',
              'nomatch' => 'AI chưa nghĩ ra món đúng ý bạn, có thể vì danh mục chưa có thứ đó. Đây là các món app tự xếp từ đồ trong tủ.',
              _ => 'AI chưa trả lời được. Đây là các món app tự xếp từ đồ trong tủ.',
            }),
            const SizedBox(height: 14),
          ],
          Panel(children: [for (final i in ideas.list) if (i.dish != null || store.recipeOf(i.recipeId!) != null) _row(context, i)]),
        ],
      ),
    ),
  );

  Widget _row(BuildContext context, Idea idea) {
    final catalog = store.fridge!.catalog, recipe = idea.dish ?? store.recipeOf(idea.recipeId!)!;
    final short = [for (final i in shortages(recipe, servings, store.fridge!, today)) if (!catalog.isSpice(catalog.foodOf(i.foodId))) midSentence(catalog.foodOf(i.foodId).name)];
    // Món AI chọn đã có câu giải thích riêng.
    final soon = idea.why.isEmpty ? [for (final id in (store.suggestions[idea.recipeId]?.expiring ?? const <int>[]).take(2)) midSentence(catalog.foodOf(id).name)] : const <String>[];
    return ListRow(
      leading: DishTile(store, recipe),
      title: recipe.name,
      subtitle: idea.why.isNotEmpty ? idea.why : soon.isEmpty ? null : 'Dùng ${soon.join(', ')} sắp hết hạn',
      detail: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (idea.dish != null) const Tag('Món mới', active: true),
          Text(short.isEmpty ? 'Đủ đồ' : 'Mua thêm ${short.take(3).join(', ')}${short.length > 3 ? ' và ${short.length - 3} món nữa' : ''}', style: AppText.small.copyWith(color: short.isEmpty ? AppColors.green : null)),
        ],
      ),
      showChevron: true,
      onTap: () => _open(context, idea),
    );
  }
}

/// Món AI vừa soạn, chưa có trong nhà: đọc trước, lưu thành công thức rồi mới nấu hay xếp lịch.
class _NewDishPage extends StatefulWidget {
  const _NewDishPage({required this.store, required this.idea, required this.today});

  final HomeStore store;
  final Idea idea;
  final DateTime today;

  @override
  State<_NewDishPage> createState() => _NewDishPageState();
}

class _NewDishPageState extends State<_NewDishPage> with FormSubmit {
  final _request = RequestKey();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final d = widget.idea.dish!;
    await submit({}, () async {
      final id = await widget.store.saveRecipe(null, (name: d.name, servings: d.servings, steps: d.steps, kind: d.kind, ingredients: d.ingredients), _request);
      if (!mounted) return;
      final done = await Navigator.of(context).push<Outcome>(MaterialPageRoute(builder: (_) => RecipePage(store: widget.store, recipeId: id, today: widget.today, justSaved: true)));
      close(done);
    });
    if (mounted && formError != null && _scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final dish = widget.idea.dish!;
    return ActionPage(
      header: PageHeader(dish.name, subtitle: 'Cho ${dish.servings} người'),
      action: PrimaryButton('Lưu vào công thức của nhà', busy: busy, onPressed: _save),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          ...formErrorBox,
          const NoteBox(icon: LucideIcons.info, text: 'Món này do AI soạn. Bạn đọc kỹ nguyên liệu và cách nấu trước khi làm theo.'),
          const SizedBox(height: 16),
          RecipeView(recipe: dish, people: dish.servings, fridge: widget.store.fridge!, today: widget.today),
        ],
      ),
    );
  }
}
