import 'package:flutter/material.dart';
import '../../domain/entities/machine.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/responsive_utils.dart';

class MachineCard extends StatelessWidget {
  final Machine machine;
  final VoidCallback onTap;

  const MachineCard({
    super.key,
    required this.machine,
    required this.onTap,
  });

  Color _getStatusColor() {
    switch (machine.status) {
      case MachineStatus.run:
        return AppTheme.statusRun;
      case MachineStatus.idle:
        return AppTheme.statusIdle;
      case MachineStatus.off:
        return AppTheme.statusOff;
    }
  }

  String _getStatusText() {
    switch (machine.status) {
      case MachineStatus.run:
        return AppStrings.run;
      case MachineStatus.idle:
        return AppStrings.idle;
      case MachineStatus.off:
        return AppStrings.off;
    }
  }

  IconData _getStatusIcon() {
    switch (machine.status) {
      case MachineStatus.run:
        return Icons.play_circle_filled;
      case MachineStatus.idle:
        return Icons.pause_circle_filled;
      case MachineStatus.off:
        return Icons.stop_circle;
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor();
    final isMobile = ResponsiveUtils.isMobile(context);
    
    return Card(
      elevation: 4,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 8.0 : 16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _getStatusIcon(),
                size: isMobile ? 32 : 48,
                color: statusColor,
              ),
              SizedBox(height: isMobile ? 6 : 12),
              Text(
                machine.name,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: ResponsiveUtils.responsiveFontSize(
                        context,
                        mobile: 14,
                        tablet: 18,
                        desktop: 20,
                      ),
                    ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: isMobile ? 2 : 4),
              Text(
                machine.type.toUpperCase(),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: ResponsiveUtils.responsiveFontSize(
                        context,
                        mobile: 10,
                        tablet: 12,
                        desktop: 14,
                      ),
                    ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: isMobile ? 4 : 8),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 8 : 12,
                  vertical: isMobile ? 4 : 6,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor, width: 1),
                ),
                child: Text(
                  _getStatusText(),
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                    fontSize: ResponsiveUtils.responsiveFontSize(
                      context,
                      mobile: 10,
                      tablet: 11,
                      desktop: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
