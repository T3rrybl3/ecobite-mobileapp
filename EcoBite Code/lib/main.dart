import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mad_proj/firebase_options.dart';
import 'package:mad_proj/services/cart_service.dart';
import 'package:mad_proj/services/estimate_service.dart';
import 'package:provider/provider.dart';
import 'app_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'repos/firestore/firestore_customer_repo.dart';
import 'repos/firestore/firestore_vendor_repo.dart';
import 'repos/firestore/firestore_stall_repo.dart';
import 'repos/firestore/firestore_order_repo.dart';
import 'services_fs/auth_service_fs.dart';
import 'services_fs/order_service_fs.dart';
import 'services_fs/vendor_service_fs.dart';
import 'services_fs/subscription_service_fs.dart';
import 'state/session_state.dart';
import 'repos/firestore/firestore_admin_repo.dart';
import 'repos/firestore/firestore_subscription_repo.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await dotenv.load(fileName: ".env");
  final db = FirebaseFirestore.instance;
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SessionState()),
        Provider(create: (_) => FirestoreCustomerRepo(db: db)),
        Provider(create: (_) => FirestoreVendorRepo(db: db)),
        Provider(create: (_) => FirestoreStallRepo(db: db)),
        Provider(create: (_) => FirestoreOrderRepo(db: db)),
        Provider(create: (_) => FirestoreAdminRepo(db: db)),
        Provider(create: (_) => FirestoreSubscriptionRepo(db: db)),

        Provider(
          create: (ctx) => OrderServiceFS(
            orders: ctx.read<FirestoreOrderRepo>(),
            customers: ctx.read<FirestoreCustomerRepo>(),
            stalls: ctx.read<FirestoreStallRepo>(),
            db: db,
          ),
        ),
        Provider(
          create: (ctx) => AuthServiceFS(
            session: ctx.read<SessionState>(),
            customers: ctx.read<FirestoreCustomerRepo>(),
            vendors: ctx.read<FirestoreVendorRepo>(),
            admins: ctx.read<FirestoreAdminRepo>(),
          ),
        ),

        ChangeNotifierProvider(create: (_) => CartService()),
        Provider(create: (_) => EstimateService()),
        Provider(
          create: (ctx) => SubscriptionServiceFS(
            customers: ctx.read<FirestoreCustomerRepo>(),
            subs: ctx.read<FirestoreSubscriptionRepo>(),
          ),
        ),

        Provider(
          create: (ctx) => VendorServiceFS(
            session: ctx.read<SessionState>(),
            orders: ctx.read<FirestoreOrderRepo>(),
            stalls: ctx.read<FirestoreStallRepo>(),
            vendors: ctx.read<FirestoreVendorRepo>(),
          ),
        ),
      ],
      child: const EcoBiteApp(),
    ),
  );
}

class EcoBiteApp extends StatelessWidget {
  const EcoBiteApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'EcoBite',
      theme: ThemeData(
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
          backgroundColor: Colors.teal,
          foregroundColor: Colors.white,
        ),

        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        chipTheme: ChipThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),

        useMaterial3: true,
        colorSchemeSeed: Colors.teal,
        scaffoldBackgroundColor: Colors.grey.shade50,
        cardTheme: CardThemeData(
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ),
      onGenerateRoute: AppRouter.onGenerateRoute,
      initialRoute: AppRoutes.roleSelect,
    );
  }
}
