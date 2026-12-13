import 'package:bus_koi/prac/model/Beneficiary.dart';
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
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => BeneficiaryDetailsScreen(id: p.id),
              ),
            );
          },
        );
      },
    );
  }
}
