import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:bus_koi/prac/ui/add_beneficiary_screen.dart';
import 'package:bus_koi/prac/ui/vm/beneficiary_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'beneficiary_details_screen.dart';

class BeneficiaryListScreen extends StatefulWidget {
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
      appBar: AppBar(title: const Text('Beneficiary List')),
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
                padding: const EdgeInsets.all(16.0),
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
              padding: const EdgeInsets.all(16.0),
              child: Center(child: Text("No more beneficiaries")),
            );
          }

          final p = filtered[index];
          return ListTile(
            key: ValueKey(p.id),
            isThreeLine: true,
            title: Text(p.name),
            subtitle: Text(p.address),
            onTap: () async {
              final updated = await Navigator.push<BeneficiaryDetailResult>(
                context,
                MaterialPageRoute(
                  builder: (context) => BeneficiaryDetailsScreen(id: p.id),
                ),
              );

              if (!mounted || updated == null) return;
              if (updated.deleted) {
                vm.deleteLocally(updated.updated!.id);
              } else if (updated.updated != null) {
                vm.updateLocally(updated.updated!);
              }
            },
          );
        },
      ),
    );
  }

  Future<void> _goToAddBeneficiary() async {
    final benficiary = await Navigator.push<Beneficiary>(
      context,
      MaterialPageRoute(builder: (context) => AddBeneficiaryScreen()),
    );

    if (!mounted || benficiary == null) return;
    context.read<BeneficiaryViewmodel>().insertLocally(benficiary);
  }
}
