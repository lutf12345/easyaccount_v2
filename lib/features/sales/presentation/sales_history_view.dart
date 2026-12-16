import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/data_providers.dart';
import '../../../app/theme.dart';
import '../../../core/auth/auth_providers.dart';
import '../../../core/clock.dart';
import '../../../core/ui/state_views.dart';
import '../application/pos_providers.dart';
import '../domain/sale.dart';
import 'sale_detail_page.dart';

typedef _HistoryQuery = ({HistoryRange range, String query});

final _historyProvider = FutureProvider.autoDispose.family<List<Sale>, _HistoryQuery>((ref, q) async {
  ref.watch(dataRevisionProvider);
  await ref.watch(demoDataProvider.future);
  final session = ref.watch(sessionProvider);
  if (session == null) return const [];
  return ref.watch(salesServiceProvider).history(
        actor: session,
        from: q.range.from(ref.watch(clockProvider)()),
        query: q.query,
      );
});

/// Past sales, newest first. Cashiers see only their own.
class SalesHistoryView extends ConsumerStatefulWidget {
  const SalesHistoryView({super.key});

  @override
  ConsumerState<SalesHistoryView> createState() => _SalesHistoryViewState();
}

class _SalesHistoryViewState extends ConsumerState<SalesHistoryView> {
  var _range = HistoryRange.today;
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final sales = ref.watch(_historyProvider((range: _range, query: _query)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 320,
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Sale number or product',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              SegmentedButton<HistoryRange>(
                segments: [
                  for (final r in HistoryRange.values)
                    ButtonSegment(value: r, label: Text(r.label)),
                ],
                selected: {_range},
                onSelectionChanged: (s) => setState(() => _range = s.first),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: sales.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(message: '$e'),
            data: (list) {
              if (list.isEmpty) {
                return const EmptyView(
                  icon: Icons.receipt_outlined,
                  title: 'No sales found',
                  message: 'Try a longer date range or a different search.',
                );
              }
              final time = DateFormat('d MMM, h:mm a');
              return ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final s = list[i];
                  return ListTile(
                    key: ValueKey('sale-tile-$i'),
                    title: Text('${s.saleNo} · ${time.format(s.createdAt)}'),
                    subtitle: Text('${s.itemCount} items · ${s.paymentMethod.label}'
                        ' · ${s.cashierName}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (s.status != SaleStatus.completed) ...[
                        SaleStatusChip(status: s.status),
                        const SizedBox(width: 8),
                      ],
                      Text(s.total.format(),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ]),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => SaleDetailPage(saleId: s.id),
                    )),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class SaleStatusChip extends StatelessWidget {
  const SaleStatusChip({super.key, required this.status});

  final SaleStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      SaleStatus.completed => BBColors.success,
      SaleStatus.voided => BBColors.error,
      SaleStatus.partiallyRefunded || SaleStatus.refunded => BBColors.warning,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(status.label,
          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}
