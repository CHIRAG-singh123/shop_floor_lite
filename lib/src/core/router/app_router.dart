import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/signup_screen.dart';
import '../../features/auth/presentation/screens/role_selection_screen.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/dashboard/presentation/screens/machine_detail_screen.dart';
import '../../features/downtime/presentation/screens/downtime_screen.dart';
import '../../features/maintenance/presentation/screens/maintenance_screen.dart';
import '../../features/alerts/presentation/screens/alerts_screen.dart';
import '../../features/operator_alerts/presentation/screens/operator_alert_screen.dart';
import '../../features/operator_management/presentation/screens/operator_management_screen.dart';
import '../../features/reports/presentation/screens/reports_screen.dart';
import '../../features/history/presentation/screens/history_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/login',
  routes: [
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/signup',
      builder: (context, state) => const SignUpScreen(),
    ),
    // DEPRECATED: Role selection is now done during registration
    // Keeping this route for backward compatibility but it's no longer used
    GoRoute(
      path: '/role-selection',
      builder: (context, state) {
        final email = state.uri.queryParameters['email'] ?? '';
        return RoleSelectionScreen(email: email);
      },
    ),
    GoRoute(
      path: '/dashboard',
      builder: (context, state) => const DashboardScreen(),
    ),
    GoRoute(
      path: '/machine/:id',
      builder: (context, state) {
        final machineId = state.pathParameters['id'] ?? '';
        return MachineDetailScreen(machineId: machineId);
      },
    ),
    GoRoute(
      path: '/downtime/:machineId',
      builder: (context, state) {
        final machineId = state.pathParameters['machineId'] ?? '';
        return DowntimeScreen(machineId: machineId);
      },
    ),
    GoRoute(
      path: '/maintenance/:machineId',
      builder: (context, state) {
        final machineId = state.pathParameters['machineId'] ?? '';
        return MaintenanceScreen(machineId: machineId);
      },
    ),
    GoRoute(
      path: '/operator-alert/:machineId',
      builder: (context, state) {
        final machineId = state.pathParameters['machineId'] ?? '';
        return OperatorAlertScreen(machineId: machineId);
      },
    ),
    GoRoute(
      path: '/alerts',
      builder: (context, state) => const AlertsScreen(),
    ),
    GoRoute(
      path: '/operator-management',
      builder: (context, state) {
        final tabParam = state.uri.queryParameters['tab'];
        final initialTabIndex = tabParam != null ? int.tryParse(tabParam) : null;
        return OperatorManagementScreen(initialTabIndex: initialTabIndex);
      },
    ),
    GoRoute(
      path: '/reports',
      builder: (context, state) => const ReportsScreen(),
    ),
    GoRoute(
      path: '/history',
      builder: (context, state) => const HistoryScreen(),
    ),
  ],
);
