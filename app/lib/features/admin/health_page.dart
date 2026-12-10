import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/admin.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../data/text.dart';
import '../../ui/buttons.dart';
import '../../ui/headers.dart';
import '../../ui/panels.dart';
import '../../ui/tab_page.dart';
import '../../ui/tokens.dart';
import 'admin_load.dart';

/// Máy chủ trả lời nhanh hay chậm, chỗ nào tốn thời gian, vừa có lỗi gì.
class HealthPage extends StatefulWidget {
  const HealthPage({super.key, required this.api});

  final ApiClient api;

  @override
  State<HealthPage> createState() => _HealthPageState();
}

class _HealthPageState extends State<HealthPage> with AdminLoad<Health, HealthPage> {
  /// Quá chừng này thì người dùng thấy phải chờ.
  static const _slow = 500;

  @override
  Future<Health> fetch() async => Health.fromJson((await widget.api.get('/admin/health'))! as Json);

  static String _ms(double ms) => ms >= 1000 ? '${formatNumber((ms / 100).round() / 10)} giây' : '${ms < 10 ? formatNumber(ms) : formatNumber(ms.round())} ms';
  static String _size(int bytes) => '${formatNumber((bytes / 1024 / 1024).round())} MB';

  @override
  Widget build(BuildContext context) => ActionPage(
    messenger: messenger,
    header: PageHeader('Hiệu suất máy chủ', subtitle: 'Quản trị viên', trailing: AppIconButton(icon: LucideIcons.refreshCw, label: 'Làm mới', onPressed: load)),
    action: retryButton,
    body: loaded(
      (h) => [
        ..._facts('Từ lúc bật máy chủ, ${clockDate(h.startedAt)}', {
          'Số lần app gọi': formatNumber(h.count),
          'Trả lời trung bình': _ms(h.average),
          '95% số lần nhanh hơn': _ms(h.p95),
          'Lỗi máy chủ': h.failed == 0 ? 'Không có' : '${formatNumber(h.failed)} lần',
        }),
        ..._facts('Hiện tại', {
          'Cơ sở dữ liệu trả lời': _ms(h.database),
          'Bộ nhớ đang dùng': _size(h.memory),
          'Dung lượng dữ liệu': _size(h.totals['bytes']!),
          'Tài khoản': formatNumber(h.totals['users']!),
          'Gia đình': formatNumber(h.totals['households']!),
          'Danh sách mua': formatNumber(h.totals['lists']!),
          'Món trong các tủ': formatNumber(h.totals['items']!),
        }),
        _title('Tốn thời gian nhất'),
        Text('Cộng mọi lần gọi lại. Muốn máy chủ nhanh hơn thì xem các mục đầu trước.', style: AppText.small),
        const SizedBox(height: 8),
        if (h.routes.isEmpty) Text('Chưa có số liệu.', style: AppText.body.copyWith(color: AppColors.muted)) else Panel(children: [for (final r in h.routes) _route(r)]),
        const SizedBox(height: 20),
        _title('Lỗi gần đây'),
        const SizedBox(height: 8),
        if (h.errors.isEmpty)
          Text('Không có lỗi nào từ lúc bật máy chủ.', style: AppText.body.copyWith(color: AppColors.muted))
        else
          Panel(children: [for (final e in h.errors) ListRow(title: e.route, subtitle: [clockDate(e.at), e.kind, ?e.where].join(' · '))]),
      ],
    ),
  );

  Widget _title(String text) => Semantics(header: true, child: Text(text, style: AppText.section));

  List<Widget> _facts(String title, Map<String, String> facts) => [
    _title(title),
    const SizedBox(height: 8),
    Panel(
      children: [
        for (final MapEntry(:key, :value) in facts.entries)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Expanded(child: Text(key, style: AppText.body)),
                const SizedBox(width: 12),
                Text(value, style: AppText.body.copyWith(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
      ],
    ),
    const SizedBox(height: 20),
  ];

  Widget _route(RouteTime r) => ListRow(
    title: r.route,
    subtitle: '${formatNumber(r.count)} lần · trung bình ${_ms(r.average)} · 95% dưới ${_ms(r.p95)}${r.failed > 0 ? ' · ${r.failed} lỗi' : ''}',
    trailing: r.p95 > _slow ? const Tag('Chậm') : null,
  );
}
