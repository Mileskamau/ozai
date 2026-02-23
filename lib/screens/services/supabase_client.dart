import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static final SupabaseService _instance = SupabaseService._internal();
  factory SupabaseService() => _instance;
  SupabaseService._internal();

  static const String supabaseUrl = 'https://vsenilxxqxqloerhdpxj.supabase.co';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZzZW5pbHh4cXhxbG9lcmhkcHhqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjQzMjQzMzUsImV4cCI6MjA3OTkwMDMzNX0.tldAiKtWTulRCUBCFWoViawctdq-3SaKy1yjkUn4xxY';

  Future<void> initialize() async {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  }

  SupabaseClient get client => Supabase.instance.client;
}
