import 'package:dio/dio.dart';

class ProfileApi {
  final Dio dio;

  ProfileApi(this.dio);

  Future<Map<String, dynamic>> getMe({required String token}) async {
    final res = await dio.get(
      "/me",
      options: Options(
        headers: {"Authorization": "Bearer $token"},
      ),
    );
    return Map<String, dynamic>.from(res.data);
  }

  Future<void> deleteAccount({required String token}) async {
    Future<Response> deleteAt(String path) => dio.delete(
      path,
      options: Options(
        headers: {"Authorization": "Bearer $token"},
      ),
    );

    try {
      await deleteAt("/me");
    } on DioException catch (e) {
      final status = e.response?.statusCode ?? 0;
      if (status == 404 || status == 405) {
        await deleteAt("/auth/me");
      } else {
        rethrow;
      }
    }
  }

  Future<Map<String, dynamic>> updateMe({
    required String token,
    String? fullName,
    String? phone,
    String? email,
    String? avatar,
  }) async {
    Future<Map<String, dynamic>> patchProfile(String path, Map<String, dynamic> body) async {
      final res = await dio.patch(
        path,
        data: body,
        options: Options(
          headers: {"Authorization": "Bearer $token"},
        ),
      );
      return Map<String, dynamic>.from(res.data);
    }

    final data = <String, dynamic>{};
    final trimmedName = fullName?.trim();
    final trimmedPhone = phone?.trim();
    final trimmedEmail = email?.trim();
    final trimmedAvatar = avatar?.trim();

    if (trimmedName != null && trimmedName.isNotEmpty) {
      data["full_name"] = trimmedName;
    }
    if (trimmedPhone != null && trimmedPhone.isNotEmpty) {
      data["phone"] = trimmedPhone;
    }
    if (trimmedEmail != null && trimmedEmail.isNotEmpty) {
      data["email"] = trimmedEmail;
    }
    if (trimmedAvatar != null && trimmedAvatar.isNotEmpty) {
      data["avatar"] = trimmedAvatar;
    }

    try {
      return await patchProfile("/me", data);
    } on DioException catch (e) {
      final status = e.response?.statusCode ?? 0;
      if ((status == 404 || status == 405) && data.isNotEmpty) {
        try {
          return await patchProfile("/auth/me", data);
        } on DioException catch (e2) {
          final canRetryName = e2.response?.statusCode == 422 && data.containsKey("full_name");
          if (!canRetryName) rethrow;
        }
      } else {
        final canRetryName = status == 422 && data.containsKey("full_name");
        if (!canRetryName) rethrow;
      }

      final fallbackData = <String, dynamic>{...data};
      fallbackData["name"] = fallbackData.remove("full_name");
      try {
        return await patchProfile("/me", fallbackData);
      } on DioException catch (e3) {
        final status2 = e3.response?.statusCode ?? 0;
        if (status2 == 404 || status2 == 405) {
          return await patchProfile("/auth/me", fallbackData);
        }
        rethrow;
      }
    }
  }

  Future<String?> uploadAvatar({
    required String token,
    String? filePath,
    List<int>? bytes,
    String? fileName,
  }) async {
    if ((filePath == null || filePath.isEmpty) &&
        (bytes == null || bytes.isEmpty)) {
      throw ArgumentError("Either filePath or bytes must be provided.");
    }

    final resolvedName = (fileName != null && fileName.trim().isNotEmpty)
        ? fileName.trim()
        : (filePath ?? "avatar.jpg").split(RegExp(r"[\\\\/]")).last;

    final file = bytes != null
        ? MultipartFile.fromBytes(bytes, filename: resolvedName)
        : await MultipartFile.fromFile(filePath!, filename: resolvedName);

    final formData = FormData.fromMap({
      "file": file,
    });

    final res = await dio.post(
      "/me/avatar",
      data: formData,
      options: Options(
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "multipart/form-data",
        },
      ),
    );

    final data = Map<String, dynamic>.from(res.data);
    return data["avatar"]?.toString();
  }

  Future<Map<String, dynamic>> updatePublicProfile({
    required String token,
    String? fullName,
    String? phone,
    String? email,
    String? avatar,
    String? bio,
    String? whatsappLink,
    String? facebookLink,
    String? instagramLink,
    String? linkedinLink,
    String? xLink,
    bool? hidePrivateInfo,
    int? studyYear,
    String? studyGroup,
  }) async {
    final data = <String, dynamic>{};
    void put(String key, String? value) {
      if (value == null) return;
      data[key] = value.trim();
    }

    put("full_name", fullName);
    put("phone", phone);
    put("email", email);
    put("avatar", avatar);
    put("bio", bio);
    put("whatsapp_link", whatsappLink);
    put("facebook_link", facebookLink);
    put("instagram_link", instagramLink);
    put("linkedin_link", linkedinLink);
    put("x_link", xLink);
    if (hidePrivateInfo != null) {
      data["hide_private_info"] = hidePrivateInfo;
    }
    if (studyYear != null) {
      data["study_year"] = studyYear;
    }
    if (studyGroup != null) {
      data["study_group"] = studyGroup.trim().toUpperCase();
    }

    try {
      final res = await dio.patch(
        "/me/public-profile",
        data: data,
        options: Options(
          headers: {"Authorization": "Bearer $token"},
        ),
      );
      return Map<String, dynamic>.from(res.data);
    } on DioException catch (e) {
      final status = e.response?.statusCode ?? 0;
      if (data.containsKey("hide_private_info") &&
          (status == 400 || status == 422)) {
        data.remove("hide_private_info");
        final res = await dio.patch(
          "/me/public-profile",
          data: data,
          options: Options(
            headers: {"Authorization": "Bearer $token"},
          ),
        );
        return Map<String, dynamic>.from(res.data);
      }
      rethrow;
    }
  }
}


