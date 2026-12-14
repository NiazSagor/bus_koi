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
  bool _isDeleting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBeneficiary();
  }

  Future<void> _confirmAndDialog() async {
    if (_beneficiary == null || _isDeleting) return;

    final confirmed = await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Delete Beneficiary"),
        content: Text("are you sure you want to delete ${_beneficiary!.name}"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text("cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("delete"),
          ),
        ],
      ),
    );

    if (!mounted || confirmed == null) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      await deleteBeneficiary(_beneficiary!.id);
      if (!mounted) return;

      Navigator.pop(context, BeneficiaryDetailResult(deleted: true));
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isDeleting = false;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error $e")));
    }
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
    return PopScope<BeneficiaryDetailResult>(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Beneficiary Details'),
          actions: [
            if (_beneficiary != null) ...[
              IconButton(
                icon: const Icon(Icons.edit),
                onPressed: _isDeleting ? null : gotoEdit,
              ),
              IconButton(
                onPressed: _isDeleting ? null : _confirmAndDialog,
                icon: _isDeleting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete),
              ),
            ],
          ],
        ),
        body: _buildBody(),
      ),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.pop(context, BeneficiaryDetailResult(updated: _beneficiary));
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

class BeneficiaryDetailResult {
  final Beneficiary? updated;
  final bool deleted;

  BeneficiaryDetailResult({this.updated, this.deleted = false});
}
