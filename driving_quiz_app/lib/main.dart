import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:driving_quiz_app/views/CategoriesScreen.dart';
import 'package:driving_quiz_app/views/LoginScreen.dart';
import 'package:driving_quiz_app/views/SignUp.dart';
import 'package:driving_quiz_app/views/UserProfileFormScreen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DrivingQuizApp());
}

class DrivingQuizApp extends StatelessWidget {
  const DrivingQuizApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'منصة تعليم السياقة',
      initialRoute: '/',
      routes: {
        '/': (context) => const CategoriesScreen(),
        '/signup': (context) => const SignUpScreen(),
        '/login': (context) => const LoginScreen(),
        '/user/profile': (context) => const UserProfileFormScreen(),
      },
      locale: const Locale('ar', ''),
      supportedLocales: const [
        Locale('ar', ''),
        Locale('en', ''),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
    );
  }
}
