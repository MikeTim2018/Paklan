import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:paklan/common/bloc/app_lifecycle/app_lifecycle_cubit.dart';
import 'package:paklan/common/helper/messaging_api/api.dart';
import 'package:paklan/core/configs/theme/app_theme.dart';
import 'package:paklan/firebase_options.dart';
import 'package:paklan/presentation/home/bloc/user_info_display_cubit.dart';
import 'package:paklan/presentation/splash/bloc/splash_cubit.dart';
import 'package:paklan/presentation/splash/pages/splash.dart';
import 'package:paklan/service_locator.dart';

void main() async{
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform
  );
  const stripeKey = String.fromEnvironment('STRIPE_PUBLISHABLE_KEY');
  if (stripeKey.isNotEmpty) {
    Stripe.publishableKey = stripeKey;
    Stripe.merchantIdentifier = 'merchant.com.paklan';
    await Stripe.instance.applySettings();
  }
  await FirebaseMsgApi.instance.initialize();
  // Web OAuth client (client_type 3) from google-services.json; required on Android.
  await GoogleSignIn.instance.initialize(
    serverClientId:
        '833776742151-gfjk0cke660cst4eda1bb6an4gr69k99.apps.googleusercontent.com',
  );
  await initializeDependencies();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => SplashCubit()..appStarted()),
        BlocProvider<UserInfoDisplayCubit>(create: (context) => UserInfoDisplayCubit()..displayUserInfo(),),
        BlocProvider(create: (context) => AppLifecycleCubit(),),
        ],
        child: MaterialApp(
          theme: AppTheme.appTheme,
          debugShowCheckedModeBanner: false,
          home: const SplashPage()
        ),
    );
  }
}
