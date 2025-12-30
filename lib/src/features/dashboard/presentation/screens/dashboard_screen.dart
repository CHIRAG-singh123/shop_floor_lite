import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/providers/providers.dart';
import '../../../../core/widgets/sync_indicator.dart';
import '../../../../core/widgets/offline_banner.dart';
import '../../../../core/utils/responsive_utils.dart';
import '../../../../core/database/storage_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../widgets/machine_card.dart';
import '../providers/machine_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../auth/domain/entities/user.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  bool _isRefreshing = false;

  Future<void> _refreshData() async {
    if (_isRefreshing) return;
    
    setState(() => _isRefreshing = true);
    try {
      ref.invalidate(machinesProvider);
      // Wait a bit for the provider to refresh
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data refreshed successfully'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error refreshing data: $e'),
            duration: const Duration(seconds: 3),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProvider);
    final machinesAsync = ref.watch(machinesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.dashboard),
        // Drawer icon will automatically appear when drawer is provided
        // For operators: drawer exists, so hamburger icon shows automatically
        // For supervisors: no drawer, so no hamburger icon
        actions: [
          userAsync.when(
            data: (userData) {
              if (userData != null) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Operator Management - only for supervisors
                    if (userData.role == UserRole.supervisor)
                      IconButton(
                        icon: const Icon(Icons.people),
                        tooltip: 'Operator Management',
                        onPressed: () {
                          context.push('/operator-management');
                        },
                      ),
                    // Clear Storage - available to all users
                    IconButton(
                      icon: const Icon(Icons.delete_sweep),
                      tooltip: AppStrings.clearLocalStorage,
                      onPressed: () => _showClearStorageDialog(context, ref),
                    ),
                  ],
                );
              }
              return const SizedBox.shrink();
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          // Refresh button
          IconButton(
            icon: _isRefreshing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _isRefreshing ? null : _refreshData,
          ),
          const SyncIndicator(),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () async {
              final authRepo = ref.read(authRepositoryProvider);
              await authRepo.logout();
              // Clear cached provider state
              ref.invalidate(currentUserProvider);
              if (context.mounted) {
                context.go('/login');
              }
            },
          ),
        ],
      ),
      // Drawer is ONLY for operators - supervisors never see it
      drawer: userAsync.when(
        data: (userData) {
          // Strictly check: only operators get drawer
          if (userData != null && userData.role == UserRole.operator) {
            return _OperatorDrawer();
          }
          // Supervisors: return null to ensure no drawer
          return null;
        },
        loading: () => null,
        error: (_, __) => null,
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: userAsync.when(
              data: (userData) {
                final isSupervisor = userData != null && userData.role == UserRole.supervisor;
                return machinesAsync.when(
                  data: (machines) {
                    final managementCardsCount = isSupervisor ? 3 : 0;
                    final totalItems = managementCardsCount + machines.length;
                    
                    if (totalItems == 0) {
                      return Center(
                        child: Text(
                          AppStrings.noData,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      );
                    }
                    
                    return RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(machinesProvider);
                      },
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final crossAxisCount = ResponsiveUtils.gridColumns(context);
                          final isMobile = ResponsiveUtils.isMobile(context);
                          
                          // For 3 columns on mobile, adjust spacing and aspect ratio
                          final spacing = isMobile ? 8.0 : 16.0;
                          final aspectRatio = isMobile ? 0.85 : 1.1; // Narrower cards for 3 columns
                          
                          return GridView.builder(
                            padding: EdgeInsets.all(isMobile ? 8.0 : 16.0),
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: crossAxisCount,
                              crossAxisSpacing: spacing,
                              mainAxisSpacing: spacing,
                              childAspectRatio: aspectRatio,
                            ),
                            itemCount: totalItems,
                            itemBuilder: (context, index) {
                              // Show management cards first (indices 0-2 for supervisors)
                              if (isSupervisor && index < 3) {
                                return _ManagementCard(
                                  type: _ManagementCardType.values[index],
                                  onTap: () {
                                    context.push('/operator-management?tab=$index');
                                  },
                                );
                              }
                              // Then show machine cards
                              final machineIndex = isSupervisor ? index - 3 : index;
                              final machine = machines[machineIndex];
                              return MachineCard(
                                machine: machine,
                                onTap: () {
                                  context.push('/machine/${machine.id}');
                                },
                              );
                            },
                          );
                        },
                      ),
                    );
                  },
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (error, stack) => Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          AppStrings.error,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          error.toString(),
                          style: Theme.of(context).textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            ref.invalidate(machinesProvider);
                          },
                          child: const Text(AppStrings.retry),
                        ),
                      ],
                    ),
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const Center(child: Text('Error loading user')),
            ),
          ),
          // Bottom Navigation - ONLY for supervisors
          // Operators NEVER see bottom nav (they use drawer menu)
          userAsync.when(
            data: (userData) {
              // Strictly check: only supervisors get bottom navigation
              if (userData != null && userData.role == UserRole.supervisor) {
                return _BottomNavigation(role: userData.role);
              }
              // Operators: return empty to ensure no bottom nav
              return const SizedBox.shrink();
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
  
  void _showClearStorageDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.clearLocalStorage),
        content: const Text(
          'This will delete ALL local data including:\n'
          '• All cached data (machines, downtime, maintenance, alerts)\n'
          '• All stored images\n'
          '• Your login credentials\n\n'
          'You will be logged out and need to sign in again.\n\n'
          'This action cannot be undone. Continue?'
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(AppStrings.cancel),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                // Use force clear to ensure everything is deleted
                await StorageService.forceClearEverything();
                
                // Logout user after clearing data
                final authRepo = ref.read(authRepositoryProvider);
                await authRepo.logout();
                // Clear cached provider state
                ref.invalidate(currentUserProvider);
                
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('All local data cleared completely. Please sign in again.'),
                      backgroundColor: Colors.green,
                      duration: Duration(seconds: 3),
                    ),
                  );
                  
                  // Navigate to login screen
                  context.go('/login');
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Failed to clear data: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text(AppStrings.clear),
          ),
        ],
      ),
    );
  }
}

class _BottomNavigation extends StatelessWidget {
  final UserRole role;

  const _BottomNavigation({required this.role});

  @override
  Widget build(BuildContext context) {
    // Supervisor navigation: Dashboard, Alerts, Reports (always 3 items)
    return BottomNavigationBar(
      currentIndex: 0,
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.dashboard),
          label: AppStrings.dashboard,
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.notifications),
          label: AppStrings.alerts,
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.assessment),
          label: AppStrings.reports,
        ),
      ],
      onTap: (index) {
        if (index == 1) {
          context.push('/alerts');
        } else if (index == 2) {
          context.push('/reports');
        } else if (index == 0) {
          // Already on dashboard, do nothing
        }
      },
    );
  }
}

enum _ManagementCardType {
  operators,
  allDowntime,
  history,
}

class _ManagementCard extends StatelessWidget {
  final _ManagementCardType type;
  final VoidCallback onTap;

  const _ManagementCard({
    required this.type,
    required this.onTap,
  });

  String _getTitle() {
    switch (type) {
      case _ManagementCardType.operators:
        return AppStrings.operators;
      case _ManagementCardType.allDowntime:
        return AppStrings.allDowntime;
      case _ManagementCardType.history:
        return AppStrings.history;
    }
  }

  IconData _getIcon() {
    switch (type) {
      case _ManagementCardType.operators:
        return Icons.people;
      case _ManagementCardType.allDowntime:
        return Icons.timer;
      case _ManagementCardType.history:
        return Icons.history;
    }
  }

  Color _getColor() {
    switch (type) {
      case _ManagementCardType.operators:
        return AppTheme.primaryColor;
      case _ManagementCardType.allDowntime:
        return AppTheme.warningColor;
      case _ManagementCardType.history:
        return AppTheme.secondaryColor;
    }
  }

  String _getSubtitle() {
    switch (type) {
      case _ManagementCardType.operators:
        return 'MANAGE';
      case _ManagementCardType.allDowntime:
        return 'VIEW';
      case _ManagementCardType.history:
        return 'VIEW';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cardColor = _getColor();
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
                _getIcon(),
                size: isMobile ? 32 : 48,
                color: cardColor,
              ),
              SizedBox(height: isMobile ? 6 : 12),
              Text(
                _getTitle(),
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
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: isMobile ? 2 : 4),
              Text(
                _getSubtitle(),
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
                  color: cardColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cardColor, width: 1),
                ),
                child: Text(
                  'MANAGEMENT',
                  style: TextStyle(
                    color: cardColor,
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

class _OperatorDrawer extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const DrawerHeader(
            decoration: BoxDecoration(
              color: Colors.blue,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'Shop Floor Lite',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Operator',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dashboard),
            title: const Text(AppStrings.dashboard),
            onTap: () {
              Navigator.pop(context);
              // Already on dashboard
            },
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text(AppStrings.history),
            onTap: () {
              Navigator.pop(context);
              context.push('/history');
            },
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              'Access features through machine detail screen',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
