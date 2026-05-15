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

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF122342),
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
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          widget.noteTitle,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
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
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          const Color(0xFF1B2F5C).withAlpha(200),
                          const Color(0xFF122342).withAlpha(200),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withAlpha(26)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(26),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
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
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: "اسمك",
                              labelStyle: TextStyle(color: Colors.white.withAlpha(179)),
                              prefixIcon: Icon(
                                Icons.person_outline,
                                color: Colors.white.withAlpha(179),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              filled: true,
                              fillColor: const Color(0xFF152750).withAlpha(128),
                            ),
                            validator: InputValidators.fullName,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _mobileController,
                            style: const TextStyle(color: Colors.white),
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r"[0-9+]")),
                              LengthLimitingTextInputFormatter(15),
                            ],
                            decoration: InputDecoration(
                              labelText: "رقم الموبايل",
                              labelStyle: TextStyle(color: Colors.white.withAlpha(179)),
                              prefixIcon: Icon(
                                Icons.phone_outlined,
                                color: Colors.white.withAlpha(179),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              filled: true,
                              fillColor: const Color(0xFF152750).withAlpha(128),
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
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: "رقم الجلوس",
                              labelStyle: TextStyle(color: Colors.white.withAlpha(179)),
                              prefixIcon: Icon(
                                Icons.confirmation_number_outlined,
                                color: Colors.white.withAlpha(179),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              filled: true,
                              fillColor: const Color(0xFF152750).withAlpha(128),
                            ),
                            validator: InputValidators.seatNumber,
                          ),
                          const SizedBox(height: 24),
                          Text(
                            "ملحوظة: هذا حجز فقط بدون دفع أونلاين. سيتم تحديد مكان وموعد الاستلام لاحقًا.",
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withAlpha(179),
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
                        backgroundColor: cs.primary,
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

