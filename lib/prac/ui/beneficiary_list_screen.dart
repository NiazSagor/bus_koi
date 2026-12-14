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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Beneficiary List')),
      floatingActionButton: FloatingActionButton(
        onPressed: _goToAddBeneficiary,
        child: const Icon(Icons.add),
      ),
      body: _buildBody(),
    );
  }

  Widget? _buildBody() {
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

    return ListView.builder(
      itemCount: _beneficiaries.length,
      itemBuilder: (context, index) {
        final p = _beneficiaries[index];
        return ListTile(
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
