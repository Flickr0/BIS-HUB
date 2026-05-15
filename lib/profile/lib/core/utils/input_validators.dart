class InputValidators {
  static final RegExp _universityIdRegex = RegExp(
    r"^[A-Za-z0-9_.\u0600-\u06FF]{3,30}$",
  );
  static final RegExp _emailRegex = RegExp(r"^[^\s@]+@[^\s@]+\.[^\s@]+$");
  static final RegExp _phoneRegex = RegExp(r"^\+?\d{10,15}$");
  static final RegExp _seatNumberRegex = RegExp(r"^[A-Za-z0-9\-_/]{1,20}$");
  static final RegExp _fullNameRegex = RegExp(
    r"^[A-Za-z\u0600-\u06FF][A-Za-z\u0600-\u06FF\s'.-]{1,59}$",
  );
  static final RegExp nameCharsRegex = RegExp(r"[A-Za-z\u0600-\u06FF\s'.-]");

  static String? universityId(String? value, {bool required = true}) {
    final v = (value ?? "").trim();
    if (v.isEmpty) return required ? "Please enter your username" : null;
    if (!_universityIdRegex.hasMatch(v)) {
      return "Username must be 3-30 chars (letters, numbers, _ or .)";
    }
    return null;
  }

  static String? fullName(String? value, {bool required = true}) {
    final v = (value ?? "").trim();
    if (v.isEmpty) return required ? "Please enter your name" : null;
    if (v.length < 2) return "Name is too short";
    if (v.length > 60) return "Name is too long";
    if (!_fullNameRegex.hasMatch(v)) return "Name must contain letters only";
    return null;
  }

  static String? passwordForLogin(String? value) {
    final v = value ?? "";
    if (v.trim().isEmpty) return "Please enter your password";
    return null;
  }

  static String? passwordForRegister(String? value) {
    final v = value ?? "";
    if (v.trim().isEmpty) return "Please enter your password";
    if (v.length < 6) return "Password must be at least 6 characters";
    if (v.length > 128) return "Password is too long";
    return null;
  }

  static String? emailOptional(String? value) {
    final v = (value ?? "").trim();
    if (v.isEmpty) return null;
    if (!_emailRegex.hasMatch(v)) return "Invalid email format";
    return null;
  }

  static String? phoneOptional(String? value) {
    final v = (value ?? "").trim();
    if (v.isEmpty) return null;
    final normalized = v.replaceAll(RegExp(r"[^\d+]"), "");
    if (!_phoneRegex.hasMatch(normalized)) {
      return "Invalid phone number";
    }
    return null;
  }

  static String? phoneRequired(String? value) {
    final v = (value ?? "").trim();
    if (v.isEmpty) return "Please enter your phone number";
    return phoneOptional(v);
  }

  static String? seatNumber(String? value) {
    final v = (value ?? "").trim();
    if (v.isEmpty) return "Please enter seat number";
    if (!_seatNumberRegex.hasMatch(v)) {
      return "Invalid seat number";
    }
    return null;
  }

  static String? collegeRequired(String? value) {
    final v = (value ?? "").trim();
    if (v.isEmpty) return "Please select your college";
    return null;
  }

  static String? bioOptional(String? value, {int maxLength = 500}) {
    final v = (value ?? "").trim();
    if (v.isEmpty) return null;
    if (v.length > maxLength) return "Bio is too long";
    return null;
  }

  static String? socialLinkOptional(
    String? value, {
    required String label,
    bool allowUsername = false,
    bool allowPhone = false,
  }) {
    final v = (value ?? "").trim();
    if (v.isEmpty) return null;

    if (allowUsername && v.startsWith("@") && v.length >= 2) {
      return null;
    }

    if (allowPhone) {
      final digits = v.replaceAll(RegExp(r"[^\d]"), "");
      if (digits.length >= 10 && digits.length <= 15) {
        return null;
      }
    }

    final withScheme =
        (v.startsWith("http://") || v.startsWith("https://")) ? v : "https://$v";
    final uri = Uri.tryParse(withScheme);
    if (uri == null || uri.host.trim().isEmpty || !uri.host.contains(".")) {
      return "Invalid $label link";
    }
    return null;
  }

  static String? postBody(String? value) {
    final v = (value ?? "").trim();
    if (v.isEmpty) return "Please enter post content";
    if (v.length < 2) return "Post content is too short";
    if (v.length > 4000) return "Post content is too long";
    return null;
  }

  static String? commentBody(String? value) {
    final v = (value ?? "").trim();
    if (v.isEmpty) return "Please write a comment";
    if (v.length > 1500) return "Comment is too long";
    return null;
  }
}
