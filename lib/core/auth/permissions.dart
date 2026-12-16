/// Roles a user can hold in a business (docs/PLAN.md section 3).
enum Role {
  owner('Owner'),
  manager('Manager'),
  cashier('Cashier');

  const Role(this.label);

  final String label;
}

/// Fixed permission catalogue. Codes match the `permissions` table in
/// supabase/migrations so the app and the database speak the same names.
enum Permission {
  dashboardView('dashboard.view', 'View the dashboard'),
  salesCreate('sales.create', 'Record sales at the POS'),
  salesViewAll('sales.view_all', "View every cashier's sales"),
  salesVoid('sales.void', 'Void sales'),
  salesRefund('sales.refund', 'Refund sales'),
  productsManage('products.manage', 'Manage products and recipes'),
  inventoryManage('inventory.manage', 'Manage stock'),
  expensesCreate('expenses.create', 'Record expenses'),
  expensesApprove('expenses.approve', 'Approve expenses'),
  accountingView('accounting.view', 'View the books'),
  accountingPostManual('accounting.post_manual', 'Post manual journal entries'),
  reportsOperational('reports.operational', 'View operational reports'),
  reportsFinancial('reports.financial', 'View financial reports'),
  suppliersManage('suppliers.manage', 'Manage suppliers and purchasing'),
  customersManage('customers.manage', 'Invoice customers and record their payments'),
  settingsManage('settings.manage', 'Change business settings', ownerOnly: true),
  usersManage('users.manage', 'Manage users and permissions', ownerOnly: true),

  /// Runs the app itself: approves new users and registers their shops. It
  /// belongs to a person, not to a role in a shop, so no policy grants it.
  /// In the database it is a row in `platform_admins`.
  platformAdmin('platform.admin', 'Approve new users and register shops', ownerOnly: true);

  const Permission(this.code, this.description, {this.ownerOnly = false});

  final String code;
  final String description;

  /// Never grantable to managers or cashiers.
  final bool ownerOnly;
}

/// Default grants for configurable roles. The owner always has everything.
const defaultRolePermissions = <Role, Set<Permission>>{
  Role.manager: {
    Permission.dashboardView,
    Permission.salesCreate,
    Permission.salesViewAll,
    Permission.salesVoid,
    Permission.salesRefund,
    Permission.productsManage,
    Permission.inventoryManage,
    Permission.expensesCreate,
    Permission.reportsOperational,
    Permission.suppliersManage,
    Permission.customersManage,
  },
  Role.cashier: {
    Permission.salesCreate,
  },
};

/// The permissions in force for one business: defaults plus the owner's
/// changes. Immutable; edits return a new policy.
class PermissionPolicy {
  PermissionPolicy(Map<Role, Set<Permission>> grants)
      : _grants = {
          for (final e in grants.entries)
            if (e.key != Role.owner)
              e.key: Set.unmodifiable(e.value.where((p) => !p.ownerOnly)),
        };

  factory PermissionPolicy.defaults() =>
      PermissionPolicy(defaultRolePermissions);

  final Map<Role, Set<Permission>> _grants;

  Set<Permission> forRole(Role role) => role == Role.owner
      ? Set.unmodifiable(Permission.values.where((p) => p != Permission.platformAdmin))
      : _grants[role] ?? const {};

  bool allows(Role role, Permission permission) =>
      forRole(role).contains(permission);

  /// Returns a copy with [permission] granted or revoked for [role].
  /// Throws [ArgumentError] for the owner role or owner-only permissions.
  PermissionPolicy withGrant(Role role, Permission permission, bool granted) {
    if (role == Role.owner) {
      throw ArgumentError('The owner always has every permission.');
    }
    if (permission.ownerOnly) {
      throw ArgumentError('${permission.code} is reserved for the owner.');
    }
    final next = {
      for (final r in [Role.manager, Role.cashier]) r: {...forRole(r)},
    };
    granted ? next[role]!.add(permission) : next[role]!.remove(permission);
    return PermissionPolicy(next);
  }
}
