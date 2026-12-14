import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:bus_koi/prac/ui/edit_beneficiary_screen.dart';
import 'package:flutter/material.dart';

class BeneficiaryDetailsScreen extends StatefulWidget {
  final int id;

  const BeneficiaryDetailsScreen({super.key, required this.id});

  @override
  State<BeneficiaryDetailsScreen> createState() {
    return _BeneficiaryDetailsScreenState();
  }
}

class _BeneficiaryDetailsScreenState extends State<BeneficiaryDetailsScreen> {
  Beneficiary? _beneficiary;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBeneficiary();
  }

  Future<void> _loadBeneficiary() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final beneficiary = await fetchBeneficiary(widget.id);
      if (!mounted) return;
      setState(() {
        _beneficiary = beneficiary;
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

  Future<void> gotoEdit() async {
    if (_beneficiary == null) return;
    final updated = await Navigator.push<Beneficiary>(
      context,
      MaterialPageRoute(
        builder: (context) => EditBeneficiaryScreen(beneficiary: _beneficiary!),
      ),
    );
    if (!mounted || updated == null) return;

    setState(() {
      _beneficiary = updated;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Beneficiary>(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Beneficiary Details'),
          actions: [
            if (_beneficiary != null)
              IconButton(icon: const Icon(Icons.edit), onPressed: gotoEdit),
          ],
        ),
        body: _buildBody(),
      ),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pop(context, _beneficiary);
      },
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _loadBeneficiary,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final p = _beneficiary!;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Name: ${p.name}'),
          const SizedBox(height: 16),
          Text('Email: ${p.email}'),
          const SizedBox(height: 16),
          Text('Phone: ${p.phone}'),
          const SizedBox(height: 16),
          Text('Address: ${p.address}'),
        ],
      ),
    );
  }
}
