import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:bus_koi/prac/ui/add_beneficiary_screen.dart';
import 'package:flutter/material.dart';

import 'beneficiary_details_screen.dart';

class BeneficiaryListScreen extends StatefulWidget {
  @override
  State<BeneficiaryListScreen> createState() => _BeneficiaryListScreenState();
}

class _BeneficiaryListScreenState extends State<BeneficiaryListScreen> {
  List<Beneficiary> _beneficiaries = [];
  bool _isLoading = false;
  String? _error;

  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadBeneficiaries();
  }

  Future<void> _loadBeneficiaries() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final list = await fetchBeneficiaries();
      if (!mounted) return;
      setState(() {
        _beneficiaries = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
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
              onPressed: _loadBeneficiaries,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_beneficiaries.isEmpty) {
      return const Center(child: Text('No beneficiaries found'));
    }

    final filtered = _filteredBeneficiaries;

    if (filtered.isEmpty) {
      return Center(child: Text("No matches for $_searchQuery"));
    }

    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: filtered.length,
      itemBuilder: (context, index) {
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
                _beneficiaries.removeWhere((b) => b.id == updated.updated!.id);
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
