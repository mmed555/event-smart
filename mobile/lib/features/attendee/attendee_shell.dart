import 'package:go_router/go_router.dart';

import '../../core/material.dart';
import '../../models/user.dart';
import '../../widgets/role_shell.dart';

/// The attendee's bottom bar (Home, Explore, Tickets, AI) and "More".
class AttendeeShell extends StatelessWidget {
  const AttendeeShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => RoleShell(shell: shell, role: UserRole.attendee);
}
