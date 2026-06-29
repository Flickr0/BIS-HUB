import "package:dio/dio.dart";

import "../../api/api_client.dart";
import "../../api/endpoints.dart";

class AuthApi {
  static Future<Map<String, dynamic>> register({
    required String universityId,
    required String college,
    required String name,
    required String avatar,
    required String password,
    String? email,
    String? phone,
    bool? hidePrivateInfo,
    int studyYear = 1,
    String studyGroup = "A",
  }) async {
    final data = <String, dynamic>{
      "university_id": universityId,
      "college": college,
      "name": name,
      "avatar": avatar,
      "password": password,
      "study_year": studyYear,
      "study_group": studyGroup,
    };

    if (email != null && email.trim().isNotEmpty) {
      data["email"] = email.trim();
    }
    if (phone != null && phone.trim().isNotEmpty) {
      data["phone"] = phone.trim();
    }
    final includeHide = hidePrivateInfo == true;
    if (includeHide) {
      data["hide_private_info"] = true;
    }

    try {
      final res = await ApiClient.dio.post(
        Endpoints.register,
        data: data,
      );
      return Map<String, dynamic>.from(res.data);
    } on DioException catch (e) {
      final status = e.response?.statusCode ?? 0;
      if (includeHide && (status == 400 || status == 422)) {
        data.remove("hide_private_info");
        final res = await ApiClient.dio.post(
          Endpoints.register,
          data: data,
        );
        return Map<String, dynamic>.from(res.data);
      }
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> login({
    required String universityId,
    required String password,
  }) async {
    final res = await ApiClient.dio.post(
      Endpoints.login,
      data: {
        "university_id": universityId,
        "password": password,
      },
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> checkGoogleUser({
    required String idToken,
  }) async {
    final res = await ApiClient.dio.post(
      "/auth/check-google-user",
      data: {"id_token": idToken},
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> registerGoogle({
    required String idToken,
    required String universityId,
    required String college,
    required String name,
    String? phone,
    bool? hidePrivateInfo,
    String avatar = "male",
    int studyYear = 1,
    String studyGroup = "A",
  }) async {
    final data = <String, dynamic>{
      "id_token": idToken,
      "university_id": universityId,
      "college": college,
      "name": name,
      "avatar": avatar,
      "study_year": studyYear,
      "study_group": studyGroup,
    };
    if (phone != null) data["phone"] = phone;
    if (hidePrivateInfo != null) data["hide_private_info"] = hidePrivateInfo;

    final res = await ApiClient.dio.post(
      "/auth/register-google",
      data: data,
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> me() async {
    final res = await ApiClient.dio.get(Endpoints.me);
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> forgotPassword({
    required String phone,
  }) async {
    final res = await ApiClient.dio.post(
      "/auth/forgot-password",
      data: {
        "phone": phone,
      },
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> verifyOtp({
    required String phone,
    required String code,
  }) async {
    final res = await ApiClient.dio.post(
      "/auth/verify-otp",
      data: {
        "phone": phone,
        "code": code,
      },
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    final res = await ApiClient.dio.post(
      "/auth/reset-password",
      data: {
        "reset_token": resetToken,
        "new_password": newPassword,
      },
    );
    return Map<String, dynamic>.from(res.data);
  }
}


