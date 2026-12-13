import 'dart:convert';

import 'package:flutter/material.dart';

import '../auth/auth_session.dart';
import '../config/api_config.dart';
import '../network/api_client.dart';

class PendingPaymentsScreen extends StatefulWidget {
  const PendingPaymentsScreen({super.key});

  @override
  State<PendingPaymentsScreen> createState() => _PendingPaymentsScreenState();
}

class _PendingPaymentsScreenState extends State<PendingPaymentsScreen> {
  static const Color tanzeemGreen = Color(0xFF0B5F4A);
  static const Color tanzeemBackground = Color(0xFFF7F9F8);
  static const Color tanzeemText = Color(0xFF18221F);
  static const Color tanzeemMuted = Color(0xFF6F7D77);

  bool isLoading = true;
  bool isProcessing = false;
  String? errorMessage;

  final List<Map<String, dynamic>> pendingPayments = [];

  @override
  void initState() {
    super.initState();
    loadPendingPayments();
  }

  Future<void> loadPendingPayments() async {
    try {
      final response = await ApiClient.get(
        Uri.parse('${ApiConfig.baseUrl}/api/public/payments'),
        headers: {'Authorization': 'Bearer ${AuthSession.token}'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);

        if (!mounted) return;

        setState(() {
          pendingPayments.clear();
          pendingPayments.addAll(
            data.map((item) => Map<String, dynamic>.from(item)),
          );
          isLoading = false;
          errorMessage = null;
        });
      } else {
        if (!mounted) return;

        setState(() {
          isLoading = false;
          errorMessage = 'Failed to load pending payments';
        });
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = 'Could not connect to the server';
      });
    }
  }

  Future<void> verifyPayment(
    Map<String, dynamic> payment,
    String action, {
    String? rejectionReason,
  }) async {
    setState(() {
      isProcessing = true;
    });

    try {
      final response = await ApiClient.patch(
        Uri.parse(
          '${ApiConfig.baseUrl}/api/public/payments/${payment['submission_id']}/verify',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${AuthSession.token}',
        },
        body: jsonEncode({
          'action': action,
          if (rejectionReason != null) 'rejectionReason': rejectionReason,
        }),
      );

      final data = jsonDecode(response.body);

      if (!mounted) return;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Payment updated')),
        );

        await loadPendingPayments();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Operation failed')),
        );
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not connect to the server')),
      );
    } finally {
      if (mounted) {
        setState(() {
          isProcessing = false;
        });
      }
    }
  }

  Future<void> rejectPayment(Map<String, dynamic> payment) async {
    final controller = TextEditingController();

    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Reject payment'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason for rejection',
              hintText: 'Enter the reason',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  Navigator.pop(dialogContext, controller.text.trim());
                }
              },
              child: const Text(
                'Reject payment',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (reason == null || !mounted) return;

    await verifyPayment(payment, 'REJECT', rejectionReason: reason);
  }

  Widget buildPaymentCard(Map<String, dynamic> payment) {
    final amount = double.tryParse(payment['amount'].toString()) ?? 0;

    final customerName =
        '${payment['customer_first_name'] ?? ''} '
                '${payment['customer_last_name'] ?? ''}'
            .trim();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8ECEA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  customerName.isEmpty ? 'Customer' : customerName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: tanzeemText,
                  ),
                ),
              ),
              Text(
                '\$${amount.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: tanzeemGreen,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          _buildDetail('Sender name', payment['sender_name'] ?? '-'),

          _buildDetail('Sender phone', payment['sender_phone'] ?? '-'),

          _buildDetail(
            'Transaction reference',
            payment['transaction_reference'] ?? '-',
          ),

          _buildDetail('Payment method', payment['method'] ?? '-'),

          _buildDetail('Appointment ID', payment['appointment_id'].toString()),

          _buildDetail('Appointment date', payment['start_at'].toString()),

          _buildDetail('Customer phone', payment['customer_phone'] ?? '-'),

          const SizedBox(height: 16),

          const Text(
            'Verify that the money actually arrived in your Whish account before approving.',
            style: TextStyle(fontSize: 12, color: tanzeemMuted, height: 1.4),
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isProcessing ? null : () => rejectPayment(payment),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                  ),
                  child: const Text('Reject'),
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: ElevatedButton(
                  onPressed: isProcessing
                      ? null
                      : () => verifyPayment(payment, 'APPROVE'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: tanzeemGreen,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Approve'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDetail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: tanzeemMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: tanzeemText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: tanzeemBackground,
      appBar: AppBar(
        backgroundColor: tanzeemBackground,
        elevation: 0,
        title: const Text(
          'Pending Payments',
          style: TextStyle(color: tanzeemText, fontWeight: FontWeight.w700),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: tanzeemGreen))
          : errorMessage != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(errorMessage!),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: loadPendingPayments,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              color: tanzeemGreen,
              onRefresh: loadPendingPayments,
              child: pendingPayments.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 150),
                        Icon(
                          Icons.payments_outlined,
                          size: 55,
                          color: tanzeemMuted,
                        ),
                        SizedBox(height: 16),
                        Center(
                          child: Text(
                            'No pending payments',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: tanzeemText,
                            ),
                          ),
                        ),
                        SizedBox(height: 6),
                        Center(
                          child: Text(
                            'New customer submissions will appear here.',
                            style: TextStyle(fontSize: 12, color: tanzeemMuted),
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      itemCount: pendingPayments.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        return buildPaymentCard(pendingPayments[index]);
                      },
                    ),
            ),
    );
  }
}
