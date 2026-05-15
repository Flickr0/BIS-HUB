import "package:dio/dio.dart";
import "package:flutter/material.dart";
import 'package:flutter/services.dart';
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/app/widgets/home_list_items.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "study_api.dart";
import "files_screen.dart";

class SubjectsScreen extends StatefulWidget {
  final int year;
  final int term;

  const SubjectsScreen({
    super.key,
    required this.year,
    required this.term,
  });

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  bool _loading = true;
  String? _error;
  List<dynamic> _subjects = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await StudyApi.getSubjects(
        year: widget.year,
        term: widget.term,
      );

      setState(() {
        _subjects = data;
      });
    } on DioException catch (e) {
      setState(() {
        _error = e.response?.data?["detail"]?.toString() ?? "فشل تحميل المواد";
      });
    } catch (e) {
      setState(() => _error = "Error: $e");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (_loading) {
      content = const Center(child: CircularProgressIndicator(color: Colors.white));
    } else if (_error != null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.cloud_off, size: 56, color: Colors.white.withAlpha(179)),
              const SizedBox(height: 10),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withAlpha(204),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: _load,
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: Colors.white.withAlpha(128))),
                child: const Text("إعادة المحاولة"),
              ),
            ],
          ),
        ),
      );
    } else if (_subjects.isEmpty) {
      content = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 60, color: Colors.white.withAlpha(179)),
            const SizedBox(height: 10),
            Text("مفيش مواد لسه", style: TextStyle(color: Colors.white.withAlpha(204))),
          ],
        ),
      );
    } else {
      content = ListView.separated(
        padding: EdgeInsets.fromLTRB(context.rs(16), 0, context.rs(16), context.rs(16)),
        itemCount: _subjects.length,
        separatorBuilder: (_, __) => SizedBox(height: context.rs(12)),
        itemBuilder: (context, i) {
          final raw = _subjects[i];
          if (raw is! Map) return const SizedBox.shrink();
          // WHY: Avoid cloning map entries on every row build.
          final s = raw is Map<String, dynamic>
              ? raw
              : raw.cast<String, dynamic>();
          final name = s["name"]?.toString() ?? "Subject";
          final id = (s["id"] as num?)?.toInt();

          if (id == null) return const SizedBox.shrink();

          return HomeListMenuItem(
            title: name,
            subtitle: "تصفح الملفات والملخصات",
            icon: Icons.book_outlined,
            iconColor: const Color(0xFF37318B),
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => FilesScreen(
                    subjectId: id,
                    subjectName: name,
                  ),
                ),
              );
            },
          );
        },
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          "الفرقة ${widget.year} - ترم ${widget.term}",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: context.sp(20, min: 18, max: 22),
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
             child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                 SizedBox(height: context.rs(kToolbarHeight)),
                 Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: content,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
