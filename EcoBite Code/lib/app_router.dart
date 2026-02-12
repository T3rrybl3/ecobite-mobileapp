import 'package:flutter/material.dart';

import 'screens/role_select_screen.dart';
import 'screens/login_screen.dart';
import 'screens/customer_signup_screen.dart';

import 'screens/customer/stall_menu_screen.dart';

import 'screens/vendor/vendor_order_detail_screen.dart';

import 'screens/admin/admin_login_screen.dart';
import 'screens/admin/admin_dashboard_screen.dart';
import 'screens/admin/admin_manage_stalls_screen.dart';
import 'screens/admin/admin_manage_vendors_screen.dart';
import 'screens/admin/admin_revenue_screen.dart';

import 'screens/customer/customer_shell_screen.dart';
import 'screens/vendor/vendor_shell_screen.dart';

class AppRoutes {
  static const roleSelect = '/';
  static const login = '/login';
  static const customerSignUp = '/customerSignUp';

  static const customerHome = '/customer/home';
  static const stallMenu = '/customer/menu';
  static const cart = '/customer/cart';
  static const myOrders = '/customer/orders';
  static const subscription = '/customer/subscription';

  static const vendorDashboard = '/vendor/dashboard';
  static const vendorOrderDetail = '/vendor/orderDetail';
  static const vendorVerifyCode = '/vendor/verifyCode';
  static const vendorSettings = '/vendor/settings';
  static const vendorMenuManage = '/vendor/menuManage';
  static const vendorCompletedOrders = '/vendor/completedOrders';

  static const adminLogin = '/admin/login';
  static const adminDashboard = '/admin/dashboard';
  static const adminManageStalls = '/admin/manageStalls';
  static const adminManageVendors = '/admin/manageVendors';
  static const adminRevenue = '/admin/revenue';
}

class RouteArgsLogin {
  final bool isVendor;
  RouteArgsLogin({required this.isVendor});
}

class RouteArgsStallMenu {
  final String stallId;
  RouteArgsStallMenu({required this.stallId});
}

class RouteArgsVendorOrderDetail {
  final String orderId;
  RouteArgsVendorOrderDetail({required this.orderId});
}

class RouteArgsVendorMenuManage {
  final String stallId;
  RouteArgsVendorMenuManage({required this.stallId});
}

class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.roleSelect:
        return MaterialPageRoute(builder: (_) => const RoleSelectScreen());

      case AppRoutes.login:
        final args = settings.arguments as RouteArgsLogin;
        return MaterialPageRoute(
          builder: (_) => LoginScreen(isVendor: args.isVendor),
        );

      case AppRoutes.customerSignUp:
        return MaterialPageRoute(builder: (_) => const CustomerSignUpScreen());

      // Customer shell tabs
      case AppRoutes.customerHome:
        return MaterialPageRoute(
          builder: (_) => const CustomerShellScreen(initialIndex: 0),
        );

      case AppRoutes.cart:
        return MaterialPageRoute(
          builder: (_) => const CustomerShellScreen(initialIndex: 1),
        );

      case AppRoutes.myOrders:
        return MaterialPageRoute(
          builder: (_) => const CustomerShellScreen(initialIndex: 2),
        );

      case AppRoutes.subscription:
        return MaterialPageRoute(
          builder: (_) => const CustomerShellScreen(initialIndex: 3),
        );

      // Customer full page
      case AppRoutes.stallMenu:
        final args = settings.arguments as RouteArgsStallMenu;
        return MaterialPageRoute(
          builder: (_) => StallMenuScreen(stallId: args.stallId),
        );

      // Vendor shell tabs
      case AppRoutes.vendorDashboard:
        return MaterialPageRoute(
          builder: (_) => const VendorShellScreen(initialIndex: 0),
        );

      case AppRoutes.vendorCompletedOrders:
        return MaterialPageRoute(
          builder: (_) => const VendorShellScreen(initialIndex: 1),
        );

      case AppRoutes.vendorVerifyCode:
        return MaterialPageRoute(
          builder: (_) => const VendorShellScreen(initialIndex: 2),
        );

      case AppRoutes.vendorSettings:
        return MaterialPageRoute(
          builder: (_) => const VendorShellScreen(initialIndex: 3),
        );

      case AppRoutes.vendorMenuManage:
        // Keep accepting args so existing pushNamed calls do not crash,
        // but VendorShell fetches stallId itself.
        return MaterialPageRoute(
          builder: (_) => const VendorShellScreen(initialIndex: 4),
        );

      // Vendor full page
      case AppRoutes.vendorOrderDetail:
        final args = settings.arguments as RouteArgsVendorOrderDetail;
        return MaterialPageRoute(
          builder: (_) => VendorOrderDetailScreen(orderId: args.orderId),
        );

      // Admin
      case AppRoutes.adminLogin:
        return MaterialPageRoute(builder: (_) => const AdminLoginScreen());

      case AppRoutes.adminDashboard:
        return MaterialPageRoute(builder: (_) => const AdminDashboardScreen());

      case AppRoutes.adminManageStalls:
        return MaterialPageRoute(
          builder: (_) => const AdminManageStallsScreen(),
        );

      case AppRoutes.adminManageVendors:
        return MaterialPageRoute(
          builder: (_) => const AdminManageVendorsScreen(),
        );

      case AppRoutes.adminRevenue:
        return MaterialPageRoute(builder: (_) => const AdminRevenueScreen());

      default:
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            body: Center(child: Text('Unknown route: ${settings.name}')),
          ),
        );
    }
  }
}
