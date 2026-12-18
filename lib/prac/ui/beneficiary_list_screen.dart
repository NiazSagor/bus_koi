import 'package:bus_koi/prac/ui/beneficiary_flow.dart';
import 'package:bus_koi/prac/ui/vm/beneficiary_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class BeneficiaryListScreen extends StatefulWidget {
  const BeneficiaryListScreen({super.key});

  @override
  State<BeneficiaryListScreen> createState() => _BeneficiaryListScreenState();
}

class _BeneficiaryListScreenState extends State<BeneficiaryListScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 100) {
      _handleLoadMore();
    }
  }

  Future<void> _handleLoadMore() async {
    final error = await context.read<BeneficiaryViewmodel>().loadMore();
    if (!mounted || error == null) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text("Error $error")));
  }

  Future<void> _handleRefresh() async {
    final error = await context
        .read<BeneficiaryViewmodel>()
        .loadInitialBeneficiaries(showFullScreenLoader: false);
    if (!mounted || error == null) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text("Error $error")));
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BeneficiaryViewmodel>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beneficiary List'),
        actions: [
          if (vm.pendingSyncCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Chip(
                label: Text('${vm.pendingSyncCount} pending'),
                visualDensity: VisualDensity.compact,
              ),
            ),
          IconButton(
            tooltip: 'Sync now',
            onPressed: vm.isSyncing ? null : () => vm.syncNow(),
            icon: vm.isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _goToAddBeneficiary,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              onChanged: ((value) {
                context.read<BeneficiaryViewmodel>().setSearchQuery(value);
              }),
              controller: _searchController,
              decoration: InputDecoration(
                hintText: "Search by name or phone...",
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                suffixIcon: vm.searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          context.read<BeneficiaryViewmodel>().setSearchQuery(
                            "",
                          );
                        },
                      )
                    : null,
              ),
            ),
          ),
          Expanded(child: _buildBody(vm)),
        ],
      ),
    );
  }

  Widget _buildBody(BeneficiaryViewmodel vm) {
    if (vm.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (vm.error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(vm.error!),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                context.read<BeneficiaryViewmodel>().loadInitialBeneficiaries(
                  showFullScreenLoader: true,
                );
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (!vm.hasAnyBeneficiaries) {
      return RefreshIndicator(
        onRefresh: _handleRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: 200),
            Center(child: Text('No beneficiaries found')),
          ],
        ),
      );
    }

    final filtered = vm.beneficiaries;

    if (filtered.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _handleRefresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: 200),
            Center(child: Text("No matches for ${vm.searchQuery}")),
          ],
        ),
      );
    }

    final showFooter = vm.searchQuery.trim().isEmpty;

    return RefreshIndicator(
      onRefresh: () => _handleRefresh(),
      child: ListView.builder(
        controller: _scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: filtered.length + (showFooter ? 1 : 0),
        itemBuilder: (context, index) {
          if (showFooter && index == filtered.length) {
            if (vm.isLoadingMore) {
              return const Padding(
                padding: EdgeInsets.all(16.0),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            if (vm.hasMore) {
              return Padding(
                padding: const EdgeInsets.all(16.0),
                child: Center(
                  child: OutlinedButton(
                    onPressed: _handleLoadMore,
                    child: const Text("Load More"),
                  ),
                ),
              );
            }

            return const Padding(
              padding: EdgeInsets.all(16.0),
              child: Center(child: Text("No more beneficiaries")),
            );
          }

          final p = filtered[index];
          final isPending = vm.isPending(p.id);
          return ListTile(
            key: ValueKey(p.id),
            isThreeLine: true,
            title: Row(
              children: [
                Flexible(child: Text(p.name)),
                if (isPending) ...[
                  const SizedBox(width: 8),
                  const Text(
                    'unsynced',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange,
                    ),
                  ),
                ],
              ],
            ),
            subtitle: Text(p.address),
            onTap: () {
              Navigator.pushNamed(
                context,
                BeneficiaryRoutes.details,
                arguments: p.id,
              );
            },
          );
        },
      ),
    );
  }

  void _goToAddBeneficiary() {
    Navigator.pushNamed(context, BeneficiaryRoutes.add);
  }
}
