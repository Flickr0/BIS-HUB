import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/core/utils/input_validators.dart";
import "notes_api.dart";

class OrderNoteScreen extends StatefulWidget {
  final int noteId;
  final String noteTitle;

  const OrderNoteScreen({
    super.key,
    required this.noteId,
    required this.noteTitle,
  });

  @override
  State<OrderNoteScreen> createState() => _OrderNoteScreenState();
}

class _OrderNoteScreenState extends State<OrderNoteScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _seatController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _seatController.dispose();
    super.dispose();
  }

  void _showSnack(String msg) {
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
    HapticFeedback.lightImpact();

    setState(() => _loading = true);
    try {
      await NotesApi.orderNote(
        noteId: widget.noteId,
        name: _nameController.text.trim(),
        mobile: _mobileController.text.trim(),
        seatNumber: _seatController.text.trim(),
      );

      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: const Text("تم الحجز بنجاح ✅"),
          content: const Text(
            "تم إرسال طلبك. سنتواصل معك قريبًا لتحديد موعد ومكان الاستلام.",
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
                Navigator.pop(context);
              },
              child: const Text("تمام"),
            ),
          ],
        ),
      );
    } on DioException catch (e) {
      final msg = e.response?.data?["detail"]?.toString() ?? "فشل إرسال الطلب";
      _showSnack(msg);
    } catch (e) {
      _showSnack("Error: $e");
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
        title: Text(widget.noteTitle),
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const SizedBox(height: kToolbarHeight + 20),
                  Container(
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: colorScheme.onSurface.withAlpha(isDark ? 26 : 12)),
                      boxShadow: isDark ? [] : [
                        BoxShadow(
                          color: Colors.black.withAlpha(15),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextFormField(
                            controller: _nameController,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(60),
                            ],
                            style: TextStyle(color: colorScheme.onSurface),
                            decoration: InputDecoration(
                              labelText: "اسمك",
                              labelStyle: TextStyle(color: colorScheme.onSurface.withAlpha(179)),
                              prefixIcon: Icon(
                                Icons.person_outline,
                                color: colorScheme.onSurface.withAlpha(179),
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
                              fillColor: isDark ? colorScheme.surface : Colors.grey.withAlpha(10),
                            ),
                            validator: InputValidators.fullName,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _mobileController,
                            style: TextStyle(color: colorScheme.onSurface),
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r"[0-9+]")),
                              LengthLimitingTextInputFormatter(15),
                            ],
                            decoration: InputDecoration(
                              labelText: "رقم الموبايل",
                              labelStyle: TextStyle(color: colorScheme.onSurface.withAlpha(179)),
                              prefixIcon: Icon(
                                Icons.phone_outlined,
                                color: colorScheme.onSurface.withAlpha(179),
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
                              fillColor: isDark ? colorScheme.surface : Colors.grey.withAlpha(10),
                            ),
                            validator: InputValidators.phoneRequired,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _seatController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(20),
                            ],
                            style: TextStyle(color: colorScheme.onSurface),
                            decoration: InputDecoration(
                              labelText: "رقم الجلوس",
                              labelStyle: TextStyle(color: colorScheme.onSurface.withAlpha(179)),
                              prefixIcon: Icon(
                                Icons.confirmation_number_outlined,
                                color: colorScheme.onSurface.withAlpha(179),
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
                              fillColor: isDark ? colorScheme.surface : Colors.grey.withAlpha(10),
                            ),
                            validator: InputValidators.seatNumber,
                          ),
                          const SizedBox(height: 24),
                          Text(
                            "ملحوظة: هذا حجز فقط بدون دفع أونلاين. سيتم تحديد مكان وموعد الاستلام لاحقًا.",
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurface.withAlpha(179),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.send_outlined),
                      onPressed: _loading ? null : _submit,
                      label: const Text(
                        "إرسال الطلب",
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: colorScheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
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

