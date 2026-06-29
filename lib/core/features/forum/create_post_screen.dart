import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "package:bis_alazhar/core/utils/input_validators.dart";
import "forum_api.dart";

class CreatePostScreen extends StatefulWidget {
  final int subId;
  final String subName;

  const CreatePostScreen({
    super.key,
    required this.subId,
    required this.subName,
  });

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _formKey = GlobalKey<FormState>();
  final _bodyController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: colorScheme.onPrimary)),
        backgroundColor: colorScheme.primary,
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await ForumApi.createPost(
        subId: widget.subId,
        body: _bodyController.text.trim(),
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } on DioException catch (e) {
      _snack(e.response?.data?["detail"]?.toString() ?? "فشل إنشاء المنشور");
    } catch (e) {
      _snack("Error: $e");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text("مشاركة جديدة"),
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: EdgeInsets.all(context.rs(16)),
                children: [
                  SizedBox(height: context.rs(kToolbarHeight)),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(context.rs(12)),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(context.rs(16)),
                      border: Border.all(color: colorScheme.onSurface.withAlpha(isDark ? 26 : 12)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.forum_outlined, color: colorScheme.primary, size: context.rs(24)),
                        SizedBox(width: context.rs(10)),
                        Expanded(
                          child: Text(
                            "داخل قسم: ${widget.subName}",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onSurface,
                              fontSize: context.sp(14, min: 12, max: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: context.rs(20)),
                  TextFormField(
                    controller: _bodyController,
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: context.sp(15, min: 13, max: 17),
                    ),
                    minLines: 5,
                    maxLines: 12,
                    maxLength: 4000,
                    decoration: InputDecoration(
                      alignLabelWithHint: true,
                      labelText: "اكتب سؤالك أو محتوى المشاركة",
                      labelStyle: TextStyle(
                        color: colorScheme.onSurface.withAlpha(179),
                        fontSize: context.sp(14, min: 12, max: 16),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(20)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(20)),
                      ),
                      filled: true,
                      fillColor: isDark ? colorScheme.surface : colorScheme.onSurface.withAlpha(10),
                      contentPadding: EdgeInsets.all(context.rs(16)),
                    ),
                    validator: InputValidators.postBody,
                  ),
                  SizedBox(height: context.rs(24)),
                  SizedBox(
                    height: context.rs(52),
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: Icon(Icons.send_outlined, size: context.rs(20)),
                      onPressed: _loading ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: colorScheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      label: _loading
                          ? SizedBox(
                              height: context.rs(22),
                              width: context.rs(22),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colorScheme.onPrimary,
                              ),
                            )
                          : Text(
                              "نشر المشاركة",
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: context.sp(16, min: 14, max: 18),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
