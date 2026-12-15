import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:bus_koi/prac/ui/add_beneficiary_screen.dart';
import 'package:flutter/material.dart';

import 'beneficiary_details_screen.dart';

class BeneficiaryListScreen extends StatefulWidget {
  @override
  State<BeneficiaryListScreen> createState() => _BeneficiaryListScreenState();
}

class _BeneficiaryListScreenState extends State<BeneficiaryListScreen> {
  static const int _pageSize = 5;
  List<Beneficiary> _beneficiaries = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isRefreshing = false;
  bool _hasMore = true;
  int _currentPage = 1;
  String? _error;

  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  String _searchQuery = '';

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
    _loadInitialBeneficiaries();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 100) {
      _loadMoreBeneficiaries();
    }
  }

  Future<void> _loadInitialBeneficiaries({
    bool showFullScreenLoader = false,
  }) async {
    if (_isRefreshing) return;

    setState(() {
      if (showFullScreenLoader) {
        _isLoading = true;
      } else {
        _isRefreshing = true;
      }
      _error = null;
    });

    try {
      final list = await fetchBeneficiaries(limit: _pageSize, page: 1);
      if (!mounted) return;
      setState(() {
        _beneficiaries = list;
        _currentPage = 1;
        _hasMore = list.length == _pageSize;
        _isLoading = false;
        _isRefreshing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
        _isRefreshing = false;
      });
    }
  }

  Future<void> _loadMoreBeneficiaries() async {
    if (_isLoading || _isLoadingMore || !_hasMore || _isRefreshing) return;
    if (_searchQuery.trim().isNotEmpty) return;

    setState(() {
      _isLoadingMore = true;
    });

    final nextPage = _currentPage + 1;
    try {
      final moreItems = await fetchBeneficiaries(
        page: nextPage,
        limit: _pageSize,
      );

      if (!mounted) return;

      setState(() {
        _currentPage = nextPage;
        _beneficiaries.addAll(moreItems);
        _hasMore = moreItems.length == _pageSize;
        _isLoadingMore = false;
      });
    } catch (e) {}
  }

  List<Beneficiary> get _filteredBeneficiaries {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _beneficiaries;
    final queryDigits = query.replaceAll(RegExp(r'\D'), '');
    final result = _beneficiaries.where((person) {
      final nameMatch = person.name.toLowerCase().contains(query);
      final phoneMatch = person.phone.toLowerCase().contains(query);
      final digits = person.phone.replaceAll(RegExp(r'\D'), '');
      final matched = queryDigits.isNotEmpty && queryDigits.contains(digits);
      return nameMatch || phoneMatch || matched;
    });
    return result.toList();
  }

  @override
  Widget build(BuildContext context) {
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
                setState(() {
                  _searchQuery = value;
                });
              }),
              controller: _searchController,
              decoration: InputDecoration(
                hintText: "Search by name or phone...",
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = "";
                          });
                        },
                      )
                    : null,
              ),
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loadInitialBeneficiaries,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_beneficiaries.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadInitialBeneficiaries(showFullScreenLoader: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: 200),
            Center(child: Text('No beneficiaries found')),
          ],
        ),
      );
    }

    final filtered = _filteredBeneficiaries;

    if (filtered.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadInitialBeneficiaries(showFullScreenLoader: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: 200),
            Center(child: Text("No matches for $_searchQuery")),
          ],
        ),
      );
    }

    final showFooter = _searchQuery.trim().isEmpty;

    return RefreshIndicator(
      onRefresh: () => _loadInitialBeneficiaries(showFullScreenLoader: false),
      child: ListView.builder(
        controller: _scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: filtered.length + (showFooter ? 1 : 0),
        itemBuilder: (context, index) {
          if (showFooter && index == filtered.length) {
            if (_isLoadingMore) {
              return const Padding(
                padding: const EdgeInsets.all(16.0),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            if (_hasMore) {
              return Padding(
                padding: const EdgeInsets.all(16.0),
                child: Center(
                  child: OutlinedButton(
                    onPressed: _loadMoreBeneficiaries,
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

              setState(() {
                if (updated.deleted) {
                  _beneficiaries.removeWhere(
                    (b) => b.id == updated.updated!.id,
                  );
                } else if (updated.updated != null) {
                  final index = _beneficiaries.indexWhere(
                    (b) => b.id == updated.updated!.id,
                  );
                  if (index != -1) {
                    _beneficiaries[index] = updated.updated!;
                  }
                }
              });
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
    setState(() {
      _beneficiaries.insert(0, benficiary);
    });
  }
}
