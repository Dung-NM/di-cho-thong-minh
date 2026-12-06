import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api_client.dart';
import '../../data/home_store.dart';
import '../../data/stats.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/column_chart.dart';
import '../../ui/food_art.dart';
import '../../ui/headers.dart';
import '../../ui/inputs.dart';
import '../../ui/panels.dart';
import '../../ui/states.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import '../food/food_tile.dart';

/// Chi tiêu, món đã mua, món hay dùng, đồ bỏ đi theo tuần hoặc tháng. Bấm một cột thì cả trang theo kỳ đó.
class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.store});

  final HomeStore store;

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  /// Số cột trên biểu đồ. Máy chủ gửi thêm một kỳ cũ hơn để cột đầu cũng có cái mà so.
  static const _shown = 5;
  static const _few = 5;

  final _loaded = <StatsBy, Stats>{};
  StatsBy _by = StatsBy.month;
  String? _error;

  /// Kỳ đang xem trong [Stats.periods]; null là kỳ này.
  int? _picked;
  bool _allBought = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final by = _by;
    if (_error != null) setState(() => _error = null);
    try {
      final stats = await widget.store.stats(by);
      if (mounted) setState(() => _loaded[by] = stats);
    } on ApiException catch (e) {
      if (mounted && by == _by) setState(() => _error = e.message);
    }
  }

  void _switch(StatsBy by) {
    if (by == _by) return;
    setState(() {
      _by = by;
      _picked = null;
      _allBought = false;
      _error = null;
    });
    if (_loaded[by] == null) _load();
  }

  void _pick(int i) => setState(() {
    _picked = i;
    _allBought = false;
  });

  @override
  Widget build(BuildContext context) {
    final stats = _loaded[_by];
    return ActionPage(
      header: const PageHeader('Thống kê'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: SegmentedTabs(labels: [for (final b in StatsBy.values) b.label], index: _by.index, onChanged: (i) => _switch(StatsBy.values[i])),
          ),
          Expanded(
            child: stats == null
                ? _error == null
                      ? Center(child: Semantics(label: 'Đang tải', child: const CircularProgressIndicator(color: AppColors.green)))
                      : EmptyState(icon: LucideIcons.wifiOff, title: 'Chưa tải được thống kê', message: _error!)
                : stats.isEmpty
                ? const EmptyState(
                    icon: LucideIcons.chartColumn,
                    title: 'Chưa có gì để thống kê',
                    message: 'Khi bạn đánh dấu đã mua và lấy đồ ra khỏi tủ, số liệu sẽ hiện ở đây.',
                  )
                : _content(stats),
          ),
        ],
      ),
      action: stats == null && _error != null ? PrimaryButton('Thử lại', icon: LucideIcons.refreshCw, onPressed: _load) : null,
    );
  }

  Widget _content(Stats s) {
    final now = s.periods.length - 1, i = _picked ?? now, first = s.periods.length - _shown, p = s.periods[i];
    final cards = [_spending(s, i, first), _bought(s, p, i), _used(s, i, first), _wasted(s, i, first)];
    return ListView(
      key: PageStorageKey(_by),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [for (final (n, c) in cards.indexed) ...[if (n > 0) const SizedBox(height: 20), c]],
    );
  }

  Widget _section(String title, List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [Semantics(header: true, child: Text(title, style: AppText.section)), const SizedBox(height: 8), ...children],
  );

  Widget _chart(Stats s, int first, int selected, List<Color> colors, ChartColumn Function(int) column) =>
      ColumnChart(columns: [for (var i = first; i < s.periods.length; i++) column(i)], colors: colors, selected: selected - first, onSelect: (i) => _pick(i + first));

  static Widget _card(List<Widget> children) => Panel(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    ],
  );

  Widget _spending(Stats s, int i, int first) {
    final p = s.periods[i], isNow = i == s.periods.length - 1, change = p.spent - s.periods[i - 1].spent;
    final notes = [
      if (isNow) 'Tính đến hôm nay.' else if (change == 0) 'Bằng ${s.name(i - 1)}.' else '${change > 0 ? 'Nhiều' : 'Ít'} hơn ${s.name(i - 1)} ${moneyText(change.abs())}.',
      if (p.unpriced > 0) '${p.unpriced} món chưa ghi giá nên chưa tính vào.',
    ];
    return _section('Chi tiêu ${s.name(i)}', [
      _card([
        Text(moneyText(p.spent), style: AppText.tabTitle.copyWith(color: AppColors.ink)),
        const SizedBox(height: 2),
        Text(notes.join(' '), style: AppText.small),
        const SizedBox(height: 12),
        _chart(s, first, i, const [AppColors.green], (n) {
          final spent = s.periods[n].spent;
          return (label: s.shortName(n), parts: [spent.toDouble()], cap: shortMoney(spent), spoken: '${_capital(s.name(n))}, chi ${moneyText(spent)}');
        }),
      ]),
    ]);
  }

  Widget _bought(Stats s, Period p, int i) => _section('Đã mua ${s.name(i)}', [
    if (p.bought.isEmpty)
      Text('Chưa đánh dấu mua món nào.', style: AppText.body.copyWith(color: AppColors.muted))
    else
      Panel(
        children: [
          for (final b in _allBought ? p.bought : p.bought.take(_few))
            ListRow(
              leading: CatalogTile(s.catalog, s.catalog.foodOf(b.foodId)),
              title: s.catalog.foodOf(b.foodId).name,
              subtitle: '${b.amountText(s.catalog)}${b.times > 1 ? ' · ${b.times} lần' : ''}',
              trailing: b.spent == 0 ? null : Text(moneyText(b.spent), style: AppText.label.copyWith(fontWeight: FontWeight.w500)),
            ),
        ],
      ),
    if (!_allBought && p.bought.length > _few)
      Align(
        alignment: Alignment.centerLeft,
        child: LinkButton('Xem cả ${p.bought.length} món', onPressed: () => setState(() => _allBought = true)),
      ),
  ]);

  Widget _used(Stats s, int i, int first) {
    final p = s.periods[i], categories = s.categoriesUsed(i);
    return _section('Đã dùng ${s.name(i)}', [
      if (categories.isEmpty)
        Text('Chưa ghi lấy món nào ra dùng.', style: AppText.body.copyWith(color: AppColors.muted))
      else
        Panel(
          children: [
            for (final c in categories)
              ListRow(
                leading: FoodTile(c.art ?? FoodArt.fallback, tint: AppColors.tints[c.art] ?? AppColors.neutral),
                title: c.name,
                subtitle: '${p.usedIn(c.id, s.catalog)} lần (${s.name(i - 1)}: ${s.periods[i - 1].usedIn(c.id, s.catalog)} lần)',
                detail: Text(_capital([for (final u in p.used.where((u) => s.catalog.foodOf(u.foodId).categoryId == c.id).take(3)) midSentence(s.catalog.foodOf(u.foodId).name)].join(', ')), style: AppText.small),
                trailing: MiniColumns([for (var n = first; n < s.periods.length; n++) s.periods[n].usedIn(c.id, s.catalog)], selected: i - first),
              ),
          ],
        ),
    ]);
  }

  Widget _wasted(Stats s, int i, int first) {
    final p = s.periods[i], total = p.expiredCount + p.otherWasteCount;
    return _section('Bỏ đi ${s.name(i)}', [
      _card([
        Text(total == 0 ? 'Không bỏ món nào' : '$total món', style: AppText.tabTitle.copyWith(color: AppColors.ink)),
        const SizedBox(height: 2),
        Text(
          total == 0
              ? '${_capital(s.name(i - 1))} bỏ ${s.periods[i - 1].expiredCount + s.periods[i - 1].otherWasteCount} món.'
              : p.expiredCount == 0
              ? 'Không món nào do quá hạn.'
              : '${p.expiredCount} món do quá hạn.',
          style: AppText.small,
        ),
        const SizedBox(height: 12),
        _chart(s, first, i, const [AppColors.chartExpired, AppColors.chartOther], (n) {
          final x = s.periods[n], all = x.expiredCount + x.otherWasteCount;
          return (label: s.shortName(n), parts: [x.expiredCount.toDouble(), x.otherWasteCount.toDouble()], cap: '$all', spoken: '${_capital(s.name(n))}, bỏ $all món, ${x.expiredCount} món quá hạn');
        }),
        const SizedBox(height: 4),
        const ChartLegend([(AppColors.chartExpired, 'Quá hạn'), (AppColors.chartOther, 'Lý do khác')]),
      ]),
      if (total > 0) ...[
        const SizedBox(height: 12),
        Panel(
          children: [
            for (final w in p.wasted)
              ListRow(
                leading: CatalogTile(s.catalog, s.catalog.foodOf(w.foodId)),
                title: s.catalog.foodOf(w.foodId).name,
                subtitle: '${w.amountText(s.catalog)}${w.times > 1 ? ' · ${w.times} lần' : ''}',
                trailing: w.expired ? const Tag('Quá hạn') : null,
              ),
            for (final d in p.wastedDishes)
              ListRow(leading: const FoodTile('r_new', tint: AppColors.neutral), title: d.name, subtitle: 'Món đã nấu · ${d.servings} phần', trailing: d.expired ? const Tag('Quá hạn') : null),
          ],
        ),
      ],
    ]);
  }

  static String _capital(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}
