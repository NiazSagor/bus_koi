import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:bus_koi/prac/ui/beneficiary_flow.dart';
import 'package:bus_koi/prac/ui/vm/beneficiary_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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

  Future<void> _confirmAndDialog(Beneficiary beneficiary) async {
    if (_isDeleting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Delete Beneficiary"),
        content: Text("are you sure you want to delete ${beneficiary.name}"),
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

    if (!mounted || confirmed != true) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      await context.read<BeneficiaryViewmodel>().deleteBeneficiary(
        beneficiary.id,
      );
      if (!mounted) return;

      Navigator.pop(context);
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
      final beneficiary = await context
          .read<BeneficiaryViewmodel>()
          .fetchBeneficiary(widget.id);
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

  void gotoEdit(Beneficiary beneficiary) {
    Navigator.pushNamed(
      context,
      BeneficiaryRoutes.edit,
      arguments: beneficiary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final beneficiary =
        context.select<BeneficiaryViewmodel, Beneficiary?>(
          (vm) => vm.findById(widget.id),
        ) ??
        _beneficiary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beneficiary Details'),
        actions: [
          if (beneficiary != null) ...[
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: _isDeleting ? null : () => gotoEdit(beneficiary),
            ),
            IconButton(
              onPressed: _isDeleting ? null : () => _confirmAndDialog(beneficiary),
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
      body: _buildBody(beneficiary),
    );
  }

  Widget _buildBody(Beneficiary? beneficiary) {
    if (_isLoading && beneficiary == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && beneficiary == null) {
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

    final p = beneficiary!;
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
