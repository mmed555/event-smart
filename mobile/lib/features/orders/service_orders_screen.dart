import '../../core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../models/service_order.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'service_order_widgets.dart';

enum _OrderFilter { active, completed, closed, all }

/// Service orders for the signed-in side: the organizer (a tab of the
/// Vendors screen) or the vendor (its own screen).
class ServiceOrdersList extends ConsumerStatefulWidget {
  const ServiceOrdersList({super.key, required this.asVendor});
  final bool asVendor;

  @override
  ConsumerState<ServiceOrdersList> createState() => _ServiceOrdersListState();
}

class _ServiceOrdersListState extends ConsumerState<ServiceOrdersList> {
  _OrderFilter _filter = _OrderFilter.active;
  String _query = '';

  AutoDisposeFutureProvider<List<ServiceOrder>> get _provider => widget.asVendor ? vendorOrdersProvider : organizerOrdersProvider;

  static bool _matches(_OrderFilter f, ServiceOrder o) => switch (f) {
        _OrderFilter.active => o.status.isActive,
        _OrderFilter.completed => o.status == ServiceOrderStatus.completed,
        _OrderFilter.closed => o.status == ServiceOrderStatus.cancelled,
        _OrderFilter.all => true,
      };

  static String _label(_OrderFilter f) => switch (f) {
        _OrderFilter.active => 'ordersActive',
        _OrderFilter.completed => 'so_completed',
        _OrderFilter.closed => 'ordersClosed',
        _OrderFilter.all => 'all',
      };

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final async = ref.watch(_provider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => MessageView.error(context, e, () => ref.invalidate(_provider)),
      data: (all) {
        final q = _query.trim().toLowerCase();
        final items = [
          for (final o in all)
            if (_matches(_filter, o) &&
                (q.isEmpty ||
                    o.code.toLowerCase().contains(q) ||
                    o.eventTitle.toLowerCase().contains(q) ||
                    o.organizerName.toLowerCase().contains(q) ||
                    o.vendorName.toLowerCase().contains(q)))
              o,
        ];
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
            child: TextField(
              key: const ValueKey('orders-search'),
              onChanged: (v) => setState(() => _query = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(hintText: s.t('searchOrders'), prefixIcon: const Icon(Icons.search), isDense: true),
            ),
          ),
          SizedBox(
            height: 54,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
              children: [
                for (final f in _OrderFilter.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text('${s.t(_label(f))} · ${all.where((o) => _matches(f, o)).length}'),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(_provider.future),
              child: items.isEmpty
                  ? ListView(children: [
                      MessageView(
                        icon: Icons.assignment_outlined,
                        title: s.t('noServiceOrders'),
                        body: s.t(widget.asVendor ? 'noOrdersVendor' : 'noOrdersOrganizer'),
                      ),
                    ])
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 80),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => ServiceOrderTile(order: items[i], asVendor: widget.asVendor),
                    ),
            ),
          ),
        ]);
      },
    );
  }
}

/// Vendor: all service orders (`/v/orders`).
class ServiceOrdersScreen extends StatelessWidget {
  const ServiceOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(context.tr('serviceOrders'))),
        body: const ServiceOrdersList(asVendor: true),
      );
}
