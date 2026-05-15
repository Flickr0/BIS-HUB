import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/app/widgets/home_list_items.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "package:url_launcher/url_launcher.dart";
import "study_api.dart";

class FilesScreen extends StatefulWidget {
  final int subjectId;
  final String subjectName;

  const FilesScreen({
    super.key,
    required this.subjectId,
    required this.subjectName,
  });

  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  bool _loading = true;
  String? _error;
  List<dynamic> _files = [];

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
      final data = await StudyApi.getFiles(subjectId: widget.subjectId);
      setState(() => _files = data);
    } on DioException catch (e) {
      setState(() {
        _error = e.response?.data?["detail"]?.toString() ?? "فشل تحميل الملفات";
      });
    } catch (e) {
      setState(() => _error = "Error: $e");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;

    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF122342),
            content: Text(
              "مش قادر أفتح الرابط",
              style: TextStyle(color: Colors.white),
            ),
          ),
        );
      }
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
    } else if (_files.isEmpty) {
      content = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_off_outlined, size: 60, color: Colors.white.withAlpha(179)),
            const SizedBox(height: 10),
            Text("مفيش ملفات لسه", style: TextStyle(color: Colors.white.withAlpha(204))),
          ],
        ),
      );
    } else {
      content = ListView.separated(
        padding: EdgeInsets.fromLTRB(context.rs(16), 0, context.rs(16), context.rs(16)),
        itemCount: _files.length,
        separatorBuilder: (_, __) => SizedBox(height: context.rs(12)),
        itemBuilder: (context, i) {
          final raw = _files[i];
          if (raw is! Map) return const SizedBox.shrink();
          // WHY: Keep item reference to reduce allocation pressure in list build.
          final f = raw is Map<String, dynamic>
              ? raw
              : raw.cast<String, dynamic>();
          final title = f["title"]?.toString() ?? "File";
          final url = f["drive_url"]?.toString() ?? "";

          return HomeListMenuItem(
            title: title,
            subtitle: "افتح الملف أو حمله",
            icon: Icons.description_outlined,
            iconColor: const Color(0xFF37318B),
            onTap: () {
              HapticFeedback.lightImpact();
              _openUrl(url);
            },
            trailing: Container(
              width: context.rs(54),
              height: context.rs(54),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withAlpha(15),
              ),
              child: Icon(
                Icons.download_outlined,
                color: const Color(0xFFA6BCD9),
                size: context.rs(24),
              ),
            ),
          );
        },
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          widget.subjectName,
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
