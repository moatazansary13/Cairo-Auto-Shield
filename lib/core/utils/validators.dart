class Validators {
  Validators._();

  static String? name(String? value) {
    final ok = RegExp(r"^[\p{L}\p{M}\s.'\-]{3,60}$", unicode: true)
        .hasMatch(value?.trim() ?? '');
    return ok ? null : 'Enter a valid name (letters only)';
  }

  static String? phone(String? value) {
    final ok = RegExp(r'^01[0125]\d{8}$').hasMatch(value?.trim() ?? '');
    return ok ? null : 'Enter a valid Egyptian mobile (01xxxxxxxxx)';
  }

  static String? email(String? value) {
    final ok = RegExp(r'^[\w.+\-]+@[\w\-]+(\.[\w\-]+)+$')
        .hasMatch(value?.trim() ?? '');
    return ok ? null : 'Enter a valid email (name@example.com)';
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.length < 8) return 'Minimum 8 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
      return 'Use both letters and numbers';
    }
    return null;
  }

  static String? year(String? value) {
    final year = int.tryParse(value?.trim() ?? '');
    final max = DateTime.now().year + 1;
    if (year == null || year < 1950 || year > max) {
      return 'Enter a year between 1950 and $max';
    }
    return null;
  }

  static String? color(String? value) {
    final ok = RegExp(r'^[\p{L}\s]{3,20}$', unicode: true)
        .hasMatch(value?.trim() ?? '');
    return ok ? null : 'Enter a valid color';
  }
}
