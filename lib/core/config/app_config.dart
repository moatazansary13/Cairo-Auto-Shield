import 'package:flutter_dotenv/flutter_dotenv.dart';

class InsurancePlan {
  const InsurancePlan({
    required this.id,
    required this.name,
    required this.priceEgp,
    required this.summary,
    required this.highlights,
  });

  final String id;
  final String name;
  final int priceEgp;
  final String summary;
  final List<String> highlights;
}

class AppConfig {
  AppConfig._();

  static String get apiBaseUrl =>
      const String.fromEnvironment('API_BASE_URL').isNotEmpty || dotenv.env['API_BASE_URL']?.trim().isNotEmpty == true
          ? (const String.fromEnvironment('API_BASE_URL').isNotEmpty ? const String.fromEnvironment('API_BASE_URL') : dotenv.env['API_BASE_URL']!.trim()).replaceAll(RegExp(r'/+$'), '')
          : 'http://10.0.2.2:3000';

  static String get cloudinaryCloudName =>
      dotenv.env['CLOUDINARY_CLOUD_NAME']?.trim() ?? '';

  static String get cloudinaryApiKey =>
      dotenv.env['CLOUDINARY_API_KEY']?.trim() ?? '';

  static String get osmUserAgent =>
      dotenv.env['OSM_USER_AGENT']?.trim().isNotEmpty == true
          ? dotenv.env['OSM_USER_AGENT']!.trim()
          : 'CarInsuranceDemoApp/1.0 (student-project)';

  /// Editable yearly insurance plans (single source of truth for the app).
  static const List<InsurancePlan> plans = [
    InsurancePlan(
      id: 'basic',
      name: 'Basic',
      priceEgp: 3000,
      summary: 'Essential roadside & third-party accident coverage.',
      highlights: [
        'Emergency tow truck dispatch',
        'Third-party liability coverage',
        '24/7 accident claim submission',
      ],
    ),
    InsurancePlan(
      id: 'standard',
      name: 'Standard',
      priceEgp: 6000,
      summary: 'Balanced coverage for everyday Cairo driving.',
      highlights: [
        'Everything in Basic',
        'Collision repair at partner mechanics',
        'Priority tow dispatch & live tracking',
      ],
    ),
    InsurancePlan(
      id: 'premium',
      name: 'Premium',
      priceEgp: 10000,
      summary: 'Comprehensive protection with zero-hassle recovery.',
      highlights: [
        'Everything in Standard',
        'Full comprehensive body & glass repair',
        'Express mechanic turnaround',
      ],
    ),
  ];

  static InsurancePlan? findPlan(String? id) {
    for (final plan in plans) {
      if (plan.id == id) return plan;
    }
    return null;
  }
}
