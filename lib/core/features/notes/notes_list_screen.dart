import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:provider/provider.dart";

import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/app/widgets/home_list_items.dart";

import "controllers/notes_controller.dart";
import "note_details_screen.dart";

class NotesListScreen extends StatefulWidget {
  const NotesListScreen({super.key});

  @override
  State<NotesListScreen> createState() => _NotesListScreenState();
}

class _NotesListScreenState extends State<NotesListScreen> {
  bool _bootstrapped = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bootstrapped) return;
    _bootstrapped = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<NotesController>().ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<NotesController>();
    final colorScheme = Theme.of(context).colorScheme;

    Widget content;
    if (controller.loading && controller.items.isEmpty) {
      content = Center(
        child: CircularProgressIndicator(color: colorScheme.primary),
      );
    } else if (controller.error != null && controller.items.isEmpty) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.cloud_off,
                size: 56,
                color: colorScheme.onSurface.withAlpha(179),
              ),
              const SizedBox(height: 10),
              Text(
                controller.error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colorScheme.onSurface.withAlpha(204),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => context.read<NotesController>().refresh(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.onSurface,
                  side: BorderSide(color: colorScheme.onSurface.withAlpha(128)),
                ),
                child: const Text("إعادة المحاولة"),
              ),
            ],
          ),
        ),
      );
    } else if (controller.items.isEmpty) {
      content = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 60,
              color: colorScheme.onSurface.withAlpha(179),
            ),
            const SizedBox(height: 10),
            Text(
              "مفيش مذكرات متاحة دلوقتي",
              style: TextStyle(color: colorScheme.onSurface.withAlpha(204)),
            ),
          ],
        ),
      );
    } else {
      content = ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
        itemCount: controller.items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final n = controller.items[i];
          return _NoteCard(note: n);
        },
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text("شراء مذكرات"),
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: kToolbarHeight),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () => context.read<NotesController>().refresh(),
                    child: content,
                  ),
                ),
              ],
            ),
          ),
          if (controller.refreshing && controller.items.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.transparent,
                color: colorScheme.primary,
              ),
            ),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final Map<String, dynamic> note;

  const _NoteCard({required this.note});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final subject = note["subject_name"]?.toString() ?? "Subject";
    final price = note["price"]?.toString() ?? "0";
    final status = note["status"]?.toString() ?? "available";
    final soldOut = status == "sold_out";
    final accent = soldOut ? Colors.grey.shade700 : const Color(0xFFFFA227);

    return GestureDetector(
      onTap: soldOut
          ? null
          : () {
              HapticFeedback.lightImpact();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => NoteDetailsScreen(note: note),
                ),
              );
            },
      child: HomeSurfaceCard(
        opacity: soldOut ? 0.72 : 1,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.surface,
                ),
                child: Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent,
                    ),
                    child: Icon(
                      soldOut
                          ? Icons.inventory_2_outlined
                          : Icons.menu_book_outlined,
                      size: 30,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      subject,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: soldOut ? colorScheme.onSurface.withAlpha(120) : colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      soldOut ? "غير متاحة حاليا" : "متاحة للحجز الآن",
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurface.withAlpha(166),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.onSurface.withAlpha(12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  "$price ج",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: soldOut ? colorScheme.onSurface.withAlpha(100) : accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
