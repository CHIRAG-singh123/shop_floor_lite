import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/providers/providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/responsive_utils.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/operator_alert.dart';

class OperatorAlertScreen extends ConsumerStatefulWidget {
  final String machineId;

  const OperatorAlertScreen({super.key, required this.machineId});

  @override
  ConsumerState<OperatorAlertScreen> createState() => _OperatorAlertScreenState();
}

class _OperatorAlertScreenState extends ConsumerState<OperatorAlertScreen> {
  final _formKey = GlobalKey<FormState>();
  final _messageController = TextEditingController();
  OperatorAlertType? _selectedAlertType;
  OperatorAlertPriority? _selectedPriority;
  bool _isLoading = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendAlert() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAlertType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an alert type')),
      );
      return;
    }
    if (_selectedPriority == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a priority')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = await ref.read(currentUserProvider.future);
      if (user == null) {
        throw Exception('User not found');
      }

      final repository = ref.read(operatorAlertRepositoryProvider);
      await repository.sendAlert(
        operatorEmail: user.email,
        machineId: widget.machineId,
        tenantId: user.tenantId,
        alertType: _selectedAlertType!,
        message: _messageController.text.trim(),
        priority: _selectedPriority!,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(AppStrings.alertSent),
            backgroundColor: Colors.green,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveUtils.isMobile(context);
    final padding = ResponsiveUtils.responsivePadding(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.operatorAlert),
      ),
      body: SingleChildScrollView(
        padding: padding,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Info Card
              Card(
                color: Colors.red.withOpacity(0.1),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      const Icon(Icons.warning, color: Colors.red, size: 32),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Emergency Alert',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Colors.red,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Send an alert to supervisor for any emergency situation',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Alert Type Selection
              Text(
                AppStrings.alertType,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _AlertTypeChip(
                    label: AppStrings.safety,
                    icon: Icons.security,
                    type: OperatorAlertType.safety,
                    isSelected: _selectedAlertType == OperatorAlertType.safety,
                    onTap: () => setState(() => _selectedAlertType = OperatorAlertType.safety),
                  ),
                  _AlertTypeChip(
                    label: AppStrings.equipmentFailure,
                    icon: Icons.build_circle,
                    type: OperatorAlertType.equipmentFailure,
                    isSelected: _selectedAlertType == OperatorAlertType.equipmentFailure,
                    onTap: () => setState(() => _selectedAlertType = OperatorAlertType.equipmentFailure),
                  ),
                  _AlertTypeChip(
                    label: AppStrings.qualityIssue,
                    icon: Icons.verified_user,
                    type: OperatorAlertType.qualityIssue,
                    isSelected: _selectedAlertType == OperatorAlertType.qualityIssue,
                    onTap: () => setState(() => _selectedAlertType = OperatorAlertType.qualityIssue),
                  ),
                  _AlertTypeChip(
                    label: AppStrings.other,
                    icon: Icons.info,
                    type: OperatorAlertType.other,
                    isSelected: _selectedAlertType == OperatorAlertType.other,
                    onTap: () => setState(() => _selectedAlertType = OperatorAlertType.other),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Priority Selection
              Text(
                AppStrings.alertPriority,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _PriorityChip(
                      label: AppStrings.high,
                      priority: OperatorAlertPriority.high,
                      color: Colors.red,
                      isSelected: _selectedPriority == OperatorAlertPriority.high,
                      onTap: () => setState(() => _selectedPriority = OperatorAlertPriority.high),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PriorityChip(
                      label: AppStrings.medium,
                      priority: OperatorAlertPriority.medium,
                      color: Colors.orange,
                      isSelected: _selectedPriority == OperatorAlertPriority.medium,
                      onTap: () => setState(() => _selectedPriority = OperatorAlertPriority.medium),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PriorityChip(
                      label: AppStrings.low,
                      priority: OperatorAlertPriority.low,
                      color: Colors.blue,
                      isSelected: _selectedPriority == OperatorAlertPriority.low,
                      onTap: () => setState(() => _selectedPriority = OperatorAlertPriority.low),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Message Field
              TextFormField(
                controller: _messageController,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: AppStrings.alertMessage,
                  hintText: AppStrings.enterAlertMessage,
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.message),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return AppStrings.messageRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 32),

              // Send Button
              ElevatedButton(
                onPressed: _isLoading ? null : _sendAlert,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text(AppStrings.sendAlert),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertTypeChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final OperatorAlertType type;
  final bool isSelected;
  final VoidCallback onTap;

  const _AlertTypeChip({
    required this.label,
    required this.icon,
    required this.type,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 6),
          Text(label),
        ],
      ),
      selected: isSelected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.primaryColor.withOpacity(0.2),
      checkmarkColor: AppTheme.primaryColor,
    );
  }
}

class _PriorityChip extends StatelessWidget {
  final String label;
  final OperatorAlertPriority priority;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _PriorityChip({
    required this.label,
    required this.priority,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onTap(),
      selectedColor: color.withOpacity(0.2),
      checkmarkColor: color,
      side: BorderSide(
        color: isSelected ? color : Colors.grey,
        width: isSelected ? 2 : 1,
      ),
    );
  }
}
