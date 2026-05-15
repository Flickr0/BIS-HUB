import "dart:io";

import "package:file_picker/file_picker.dart";
import "dart:math" as math;
import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:flutter_markdown/flutter_markdown.dart";
import "package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart";
import "package:image_picker/image_picker.dart";
import "package:syncfusion_flutter_pdf/pdf.dart";

import "../../api/endpoints.dart";
import "services/assistant_api_service.dart";

class AssistantChatScreen extends StatefulWidget {
  const AssistantChatScreen({super.key});

  @override
  State<AssistantChatScreen> createState() => _AssistantChatScreenState();
}

class _AssistantMessage {
  const _AssistantMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.imageBytes,
    this.attachmentLabel,
  });

  final String text;
  final bool isUser;
  final DateTime timestamp;
  final Uint8List? imageBytes;
  final String? attachmentLabel;
}

class _AssistantSessionCache {
  static final List<Map<String, dynamic>> chatHistory =
      <Map<String, dynamic>>[];
  static final List<_AssistantMessage> messages = <_AssistantMessage>[
    _AssistantMessage(
      text: "أهلًا، أنا المساعد الذكي. اسألني في أي مادة أو مفهوم",
      isUser: false,
      timestamp: DateTime.now(),
    ),
  ];
}

class _AssistantChatScreenState extends State<AssistantChatScreen> {
  final AssistantApiService _service = AssistantApiService();
  final ImagePicker _picker = ImagePicker();
  final TextRecognizer _textRecognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<Map<String, dynamic>> _chatHistory =
      _AssistantSessionCache.chatHistory;
  final List<_AssistantMessage> _messages = _AssistantSessionCache.messages;

  bool _isSending = false;
  Uint8List? _pendingImageBytes;
  String? _pendingImagePath;
  String? _pendingPdfName;
  String? _pendingPdfText;

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF122342),
      ),
    );
  }

  Future<void> _showAttachmentOptions() async {
    if (_isSending) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            decoration: BoxDecoration(
              color: const Color(0xFF0F1A33),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withAlpha(18)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(45),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const SizedBox(height: 4),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildAttachmentOption(
                        icon: Icons.image_outlined,
                        title: "صورة",
                        subtitle: "لقطة أو صورة من المعرض",
                        accent: const Color(0xFF2ED8B6),
                        onTap: () {
                          Navigator.pop(context);
                          _pickImage();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildAttachmentOption(
                        icon: Icons.picture_as_pdf_outlined,
                        title: "PDF",
                        subtitle: "محاضرة أو ملف ملاحظات",
                        accent: const Color(0xFFFF7D7D),
                        onTap: () {
                          Navigator.pop(context);
                          _pickPdf();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) {
      return;
    }

    final bytes = await picked.readAsBytes();
    if (!mounted) {
      return;
    }

    setState(() {
      _pendingImageBytes = bytes;
      _pendingImagePath = picked.path;
      _pendingPdfName = null;
      _pendingPdfText = null;
    });
  }

  Future<void> _pickPdf() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ["pdf"],
        withData: true,
      );
      if (result == null || result.files.isEmpty) {
        return;
      }

      final file = result.files.single;
      Uint8List? bytes = file.bytes;
      if ((bytes == null || bytes.isEmpty) &&
          !kIsWeb &&
          file.path != null &&
          file.path!.isNotEmpty) {
        bytes = await File(file.path!).readAsBytes();
      }
      if (bytes == null || bytes.isEmpty) {
        _showSnack("تعذر قراءة ملف PDF. جرّب ملفًا آخر أو أعد اختياره.");
        return;
      }

      final document = PdfDocument(inputBytes: bytes);
      final extractor = PdfTextExtractor(document);
      final rawText = extractor.extractText();
      document.dispose();

      final normalizedText = _normalizePdfText(rawText);
      if (normalizedText.isEmpty) {
        _showSnack("لم يتم العثور على نص قابل للقراءة داخل ملف PDF.");
        return;
      }

      if (!mounted) {
        return;
      }
      setState(() {
        _pendingImageBytes = null;
        _pendingImagePath = null;
        _pendingPdfName = file.name;
        _pendingPdfText = normalizedText;
      });
    } catch (e) {
      final raw = e.toString();
      if (raw.contains("password") || raw.contains("encrypted")) {
        _showSnack("ملف PDF محمي بكلمة مرور أو مشفّر.");
        return;
      }
      _showSnack("حدث خطأ أثناء قراءة ملف PDF: $raw");
    }
  }

  void _removePendingAttachment() {
    if (_pendingImageBytes == null &&
        _pendingImagePath == null &&
        _pendingPdfName == null &&
        _pendingPdfText == null) {
      return;
    }

    setState(() {
      _pendingImageBytes = null;
      _pendingImagePath = null;
      _pendingPdfName = null;
      _pendingPdfText = null;
    });
  }

  Widget _buildAttachmentOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFF152749),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withAlpha(35),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accent),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white.withAlpha(165),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPendingAttachmentCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accent,
    Widget? preview,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF172B50), Color(0xFF132240)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(18)),
      ),
      child: Row(
        children: [
          if (preview != null) ...[
            preview,
            const SizedBox(width: 12),
          ] else
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: accent.withAlpha(28),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: accent),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withAlpha(165),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: Colors.white.withAlpha(14),
            shape: const CircleBorder(),
            child: IconButton(
              onPressed: _isSending ? null : _removePendingAttachment,
              icon: const Icon(Icons.close, color: Colors.white70, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _textRecognizer.close();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _inputController.text.trim();
    final imageBytes = _pendingImageBytes;
    final imagePath = _pendingImagePath;
    final pdfName = _pendingPdfName;
    final pdfText = _pendingPdfText;
    if ((text.isEmpty && imageBytes == null && pdfText == null) || _isSending) {
      return;
    }

    final assistantTimestamp = DateTime.now();
    final userMessage = _AssistantMessage(
      text: text,
      isUser: true,
      timestamp: DateTime.now(),
      imageBytes: imageBytes,
      attachmentLabel: pdfName,
    );
    final assistantPlaceholder = _AssistantMessage(
      text: "",
      isUser: false,
      timestamp: assistantTimestamp,
    );

    _inputController.clear();
    FocusScope.of(context).unfocus();

    setState(() {
      _pendingImageBytes = null;
      _pendingImagePath = null;
      _pendingPdfName = null;
      _pendingPdfText = null;
      _messages.add(userMessage);
      _messages.add(assistantPlaceholder);
      _isSending = true;
    });
    final assistantIndex = _messages.length - 1;
    final streamedText = StringBuffer();
    _scrollToBottom();

    try {
      final userContent = await _buildUserContent(
        text: text,
        imageBytes: imageBytes,
        imagePath: imagePath,
        pdfName: pdfName,
        pdfText: pdfText,
      );

      final recentHistory = _chatHistory.length <= 1
          ? List<Map<String, dynamic>>.from(_chatHistory)
          : List<Map<String, dynamic>>.from(
              _chatHistory.sublist(_chatHistory.length - 1),
            );

      final messages = <Map<String, dynamic>>[
        {"role": "system", "content": Endpoints.hfSystemPrompt},
        ...recentHistory,
        {"role": "user", "content": userContent},
      ];
      final isPdfMessage = pdfText != null;

      final answer = await _service.sendChat(
        messages: messages,
        temperature: isPdfMessage ? 0.25 : 0.4,
        topP: 0.9,
        maxTokens: 300,
        presencePenalty: 0.1,
        frequencyPenalty: 0.2,
        onToken: (token) {
          streamedText.write(token);
          if (!mounted || assistantIndex >= _messages.length) {
            return;
          }
          setState(() {
            _messages[assistantIndex] = _AssistantMessage(
              text: streamedText.toString(),
              isUser: false,
              timestamp: assistantTimestamp,
            );
          });
          _scrollToBottom();
        },
      );

      if (!mounted) {
        return;
      }
      final rawAnswer = answer.trim().isEmpty
          ? streamedText.toString().trim()
          : answer.trim();
      final finalAnswer = _decorateAssistantAnswer(rawAnswer);
      setState(() {
        _chatHistory.addAll([
          {"role": "user", "content": userContent},
          {"role": "assistant", "content": rawAnswer},
        ]);
        _messages[assistantIndex] = _AssistantMessage(
          text: finalAnswer,
          isUser: false,
          timestamp: assistantTimestamp,
        );
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      final partial = streamedText.toString().trim();
      final errorText = _friendlyErrorMessage(e);
      setState(() {
        _messages[assistantIndex] = _AssistantMessage(
          text: partial.isEmpty ? errorText : "$partial\n\n$errorText",
          isUser: false,
          timestamp: assistantTimestamp,
        );
      });
    } finally {
      if (!mounted) {
        return;
      }
      setState(() => _isSending = false);
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    });
  }

  String _friendlyErrorMessage(Object error) {
    final raw = error.toString();
    if (raw.contains("HF_TOKEN is missing")) {
      return "لم يتم إعداد مفتاح خدمة الذكاء الاصطناعي بعد. "
          "شغّل التطبيق باستخدام --dart-define=HF_TOKEN=your_token";
    }
    if (raw.contains("AI error (401)")) {
      return "مفتاح خدمة الذكاء الاصطناعي غير صحيح أو منتهي.";
    }
    if (raw.contains("AI error (429)")) {
      return "تم تجاوز حد الطلبات. حاول مرة أخرى بعد قليل.";
    }
    if (raw.contains("OCR error")) {
      return "تعذر قراءة النص من الصورة محليًا. جرّب صورة أوضح.";
    }
    if (raw.contains("Network error")) {
      return "تعذر الاتصال بالخدمة الآن. تأكد من الإنترنت وحاول مرة أخرى.";
    }
    return "تعذر الوصول للمساعد الآن. حاول مرة أخرى.";
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text("المساعد الذكي "),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                itemCount: _messages.length,
                itemBuilder: (context, index) =>
                    _MessageBubble(message: _messages[index]),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                border: Border(
                  top: BorderSide(color: colorScheme.onSurface.withAlpha(20)),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Material(
                    color: colorScheme.surface,
                    shape: const CircleBorder(),
                    child: IconButton(
                      onPressed: _showAttachmentOptions,
                      icon: Icon(
                        _pendingPdfText != null
                            ? Icons.picture_as_pdf_outlined
                            : Icons.attach_file_rounded,
                        color:
                            (_pendingImageBytes == null &&
                                _pendingPdfText == null)
                            ? colorScheme.onSurface.withAlpha(180)
                            : colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_pendingImageBytes != null)
                          _buildPendingAttachmentCard(
                            icon: Icons.image_outlined,
                            title: "تم إرفاق الصورة",
                            subtitle: "جاهزة للإرسال مع سؤالك",
                            accent: colorScheme.primary,
                            preview: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.memory(
                                _pendingImageBytes!,
                                width: 52,
                                height: 52,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        if (_pendingPdfText != null)
                          _buildPendingAttachmentCard(
                            icon: Icons.picture_as_pdf_outlined,
                            title: _pendingPdfName ?? "تم إرفاق ملف PDF",
                            subtitle: "تمت إضافة الملف للمساعد",
                            accent: const Color(0xFFFF7D7D),
                          ),
                        TextField(
                          controller: _inputController,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendMessage(),
                          decoration: InputDecoration(
                            hintText: _pendingImageBytes != null
                                ? "اكتب سؤالك عن الصورة..."
                                : _pendingPdfText != null
                                ? "اكتب سؤالك عن ملف PDF..."
                                : "اكتب سؤالك...",
                            hintStyle: TextStyle(
                              color: colorScheme.onSurface.withAlpha(100),
                            ),
                            filled: true,
                            fillColor: colorScheme.surface,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(color: colorScheme.onSurface.withAlpha(20)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          style: TextStyle(color: colorScheme.onSurface),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: colorScheme.primary,
                    shape: const CircleBorder(),
                    child: IconButton(
                      onPressed: _isSending ? null : _sendMessage,
                      icon: Icon(Icons.send_rounded, color: colorScheme.onPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<String> _buildUserContent({
    required String text,
    required Uint8List? imageBytes,
    required String? imagePath,
    required String? pdfName,
    required String? pdfText,
  }) async {
    if (pdfText != null) {
      return _buildRetrievedDocumentPrompt(
        documentText: pdfText,
        userText: text,
        defaultQuestion: "Explain this PDF in a clear and simple way.",
        sourceLabel: pdfName ?? "document.pdf",
      );
    }

    if (imagePath == null || imagePath.isEmpty) {
      return text;
    }

    final ocrText = await _extractImageText(
      imagePath: imagePath,
      imageBytes: imageBytes,
    );
    return _buildRetrievedDocumentPrompt(
      documentText: ocrText,
      userText: text,
      defaultQuestion: "Explain what is written in this image clearly.",
      sourceLabel: "OCR image text",
    );
  }

  Future<String> _extractImageText({
    required String? imagePath,
    required Uint8List? imageBytes,
  }) async {
    if (kIsWeb) {
      throw Exception("OCR error: unsupported platform.");
    }

    try {
      final textFromPath = await _tryProcessImagePath(imagePath);
      if (textFromPath.isNotEmpty) {
        return textFromPath;
      }

      if (imageBytes != null && imageBytes.isNotEmpty) {
        final tempDir = await Directory.systemTemp.createTemp("assistant_ocr_");
        final tempFile = File(
          "${tempDir.path}${Platform.pathSeparator}ocr.jpg",
        );
        await tempFile.writeAsBytes(imageBytes, flush: true);
        final textFromTemp = await _tryProcessImagePath(tempFile.path);
        if (textFromTemp.isNotEmpty) {
          return textFromTemp;
        }
      }

      throw Exception("OCR error: no readable text.");
    } catch (e) {
      throw Exception("OCR error: $e");
    }
  }

  Future<String> _tryProcessImagePath(String? imagePath) async {
    if (imagePath == null || imagePath.isEmpty) {
      return "";
    }

    final file = File(imagePath);
    if (!await file.exists()) {
      return "";
    }

    final recognized = await _textRecognizer.processImage(
      InputImage.fromFilePath(imagePath),
    );
    final normalized = recognized.text
        .replaceAll("\r", "\n")
        .replaceAll(RegExp(r"\n{3,}"), "\n\n")
        .replaceAll(RegExp(r"[ \t]{2,}"), " ")
        .trim();

    if (normalized.isEmpty) {
      return "";
    }

    const maxChars = 5000;
    if (normalized.length <= maxChars) {
      return normalized;
    }
    return "${normalized.substring(0, maxChars)}\n\n[OCR content truncated]";
  }

  String _normalizePdfText(String rawText) {
    final compact = rawText
        .replaceAll("\r", "\n")
        .replaceAll(RegExp(r"\n{3,}"), "\n\n")
        .replaceAll(RegExp(r"[ \t]{2,}"), " ")
        .trim();
    if (compact.isEmpty) {
      return "";
    }

    const maxChars = 50000;
    if (compact.length <= maxChars) {
      return compact;
    }
    return "${compact.substring(0, maxChars)}\n\n[PDF content truncated]";
  }

  String _buildRetrievedDocumentPrompt({
    required String documentText,
    required String userText,
    required String defaultQuestion,
    required String sourceLabel,
  }) {
    final effectiveQuestion = userText.trim().isEmpty
        ? defaultQuestion
        : userText.trim();
    final languageInstruction = _responseLanguageInstruction(userText);

    // Chunk first, then retrieve only the most relevant context to keep input
    // token usage low for large PDFs and OCR-heavy images.
    final chunks = _chunkDocumentText(documentText);
    final relevantChunks = _selectRelevantChunks(
      chunks: chunks,
      query: effectiveQuestion,
    );
    final excerpt = relevantChunks.isEmpty
        ? _clipForPrompt(documentText)
        : relevantChunks.join("\n\n---\n\n");

    final prompt = StringBuffer()
      ..writeln(
        "Answer using only the document excerpt below. "
        "Do not dump the whole source text. Explain clearly and briefly.",
      )
      ..writeln(languageInstruction)
      ..writeln(
        "If the excerpt is insufficient to answer fully, say that briefly.",
      )
      ..writeln()
      ..writeln("Source:")
      ..writeln(sourceLabel)
      ..writeln()
      ..writeln("Document excerpt:")
      ..writeln(excerpt)
      ..writeln()
      ..writeln("User question:")
      ..write(effectiveQuestion);

    return prompt.toString();
  }

  List<String> _chunkDocumentText(String text) {
    const targetChunkChars = 1200;
    const chunkOverlapChars = 150;
    final compact = text.trim();
    if (compact.isEmpty) {
      return const <String>[];
    }

    final chunks = <String>[];
    var start = 0;
    while (start < compact.length) {
      // Keep chunks roughly 1000-1500 chars, with a small overlap so meaning
      // is preserved when a sentence spans two chunks.
      var end = math.min(start + targetChunkChars, compact.length);
      if (end < compact.length) {
        final softBreak = compact.lastIndexOf("\n", end);
        if (softBreak > start + 500) {
          end = softBreak;
        } else {
          final spaceBreak = compact.lastIndexOf(" ", end);
          if (spaceBreak > start + 500) {
            end = spaceBreak;
          }
        }
      }

      final chunk = compact.substring(start, end).trim();
      if (chunk.isNotEmpty) {
        chunks.add(chunk);
      }

      if (end >= compact.length) {
        break;
      }
      start = math.max(end - chunkOverlapChars, start + 1);
    }

    return chunks;
  }

  List<String> _selectRelevantChunks({
    required List<String> chunks,
    required String query,
  }) {
    if (chunks.isEmpty) {
      return const <String>[];
    }

    final queryTerms = _keywordTerms(query);
    final scored = <({String text, int score, int index})>[];

    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final lowered = chunk.toLowerCase();
      var score = 0;

      if (queryTerms.isEmpty) {
        score = chunks.length - i;
      } else {
        for (final term in queryTerms) {
          if (lowered.contains(term)) {
            score += 4;
          }
        }
      }

      final headingLine = chunk.split("\n").first.trim();
      if (RegExp(r"^[A-Z][A-Za-z0-9\s\-]{3,}$").hasMatch(headingLine)) {
        score += 1;
      }
      if (i == 0) {
        score += 1;
      }

      scored.add((text: chunk, score: score, index: i));
    }

    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) {
        return byScore;
      }
      return a.index.compareTo(b.index);
    });

    const maxChunks = 2;
    const maxContextChars = 1600;
    final selected = <({String text, int index})>[];
    var totalChars = 0;

    for (final item in scored) {
      // Send only the best 1-2 chunks and keep the final context compact.
      if (selected.length >= maxChunks) {
        break;
      }

      final allowedLength = maxContextChars - totalChars;
      if (allowedLength <= 0) {
        break;
      }
      if (selected.isNotEmpty && item.text.length > allowedLength) {
        continue;
      }

      selected.add((
        text: _clipForPrompt(item.text, maxChars: allowedLength),
        index: item.index,
      ));
      totalChars += math.min(item.text.length, allowedLength);
    }

    if (selected.isEmpty) {
      return <String>[_clipForPrompt(scored.first.text)];
    }

    selected.sort((a, b) => a.index.compareTo(b.index));
    return selected.map((item) => item.text).toList();
  }

  String _clipForPrompt(String text, {int maxChars = 1600}) {
    final trimmed = text.trim();
    if (trimmed.length <= maxChars) {
      return trimmed;
    }
    return "${trimmed.substring(0, maxChars).trimRight()}...";
  }

  Set<String> _keywordTerms(String query) {
    final normalized = query.toLowerCase().replaceAll(
      RegExp(r"[^\p{L}\p{N}\s]", unicode: true),
      " ",
    );
    return normalized
        .split(RegExp(r"\s+"))
        .map((term) => term.trim())
        .where((term) => term.length >= 3)
        .toSet();
  }

  String _responseLanguageInstruction(String userText) {
    final trimmed = userText.trim();
    if (trimmed.isEmpty) {
      return "Reply in Arabic unless the user clearly asked for English.";
    }
    return _containsArabic(trimmed)
        ? "Reply fully in Arabic."
        : "Reply fully in English.";
  }

  String _decorateAssistantAnswer(String answer) {
    final trimmed = answer.trim();
    if (trimmed.isEmpty) {
      return trimmed;
    }

    final arabic = _containsArabic(trimmed);
    final cta = arabic
        ? "إذا أردت تكملة الشرح اكتب كمل."
        : "If you want a more detailed explanation, type: continue.";

    if (trimmed.contains(cta)) {
      return trimmed;
    }

    return "$trimmed\n\n$cta";
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final _AssistantMessage message;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final alignment = message.isUser
        ? Alignment.centerRight
        : Alignment.centerLeft;
    final bubbleColor = message.isUser
        ? colorScheme.primary
        : (isDark ? colorScheme.surface : Colors.grey.withAlpha(20));
    final textColor = message.isUser
        ? colorScheme.onPrimary
        : colorScheme.onSurface;
    final bubbleDirection = _containsArabic(message.text)
        ? TextDirection.rtl
        : TextDirection.ltr;

    return Align(
      alignment: alignment,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Directionality(
          textDirection: bubbleDirection,
          child: (!message.isUser && message.text.trim().isEmpty)
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colorScheme.primary,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (message.imageBytes != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          message.imageBytes!,
                          fit: BoxFit.cover,
                        ),
                      ),
                      if (message.text.trim().isNotEmpty)
                        const SizedBox(height: 10),
                    ],
                    if (message.attachmentLabel != null &&
                        message.imageBytes == null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(10),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.picture_as_pdf_outlined,
                              color: Color(0xFFFF7D7D),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                message.attachmentLabel!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (message.text.trim().isNotEmpty)
                        const SizedBox(height: 10),
                    ],
                    if (message.text.trim().isNotEmpty)
                      message.isUser
                          ? SelectableText(
                              message.text,
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                color: textColor,
                                height: 1.35,
                              ),
                            )
                          : MarkdownBody(
                              data: message.text,
                              selectable: true,
                              styleSheet: _aiMarkdownStyle(context),
                            ),
                  ],
                ),
        ),
      ),
    );
  }
}

bool _containsArabic(String input) {
  return RegExp(r"[\u0600-\u06FF]").hasMatch(input);
}

MarkdownStyleSheet _aiMarkdownStyle(BuildContext context) {
  final colorScheme = Theme.of(context).colorScheme;
  final base = TextStyle(color: colorScheme.onSurface, height: 1.55, fontSize: 15);

  return MarkdownStyleSheet(
    p: base,
    strong: base.copyWith(fontWeight: FontWeight.w700),
    em: base.copyWith(fontStyle: FontStyle.italic),
    listBullet: base.copyWith(fontSize: 14),
    h1: base.copyWith(fontSize: 19, fontWeight: FontWeight.w800),
    h2: base.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
    h3: base.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
    code: const TextStyle(
      color: Color(0xFF96FFD6),
      fontSize: 13.5,
      fontFamily: "monospace",
      height: 1.45,
    ),
    codeblockPadding: const EdgeInsets.all(10),
    codeblockDecoration: BoxDecoration(
      color: const Color(0xFF0E1B35),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.white.withAlpha(20)),
    ),
    blockquote: base.copyWith(color: Colors.white.withAlpha(220)),
    blockquotePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    blockquoteDecoration: BoxDecoration(
      border: Border(
        right: BorderSide(
          color: const Color(0xFF53D8FF).withAlpha(210),
          width: 3,
        ),
      ),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: Colors.white.withAlpha(32))),
    ),
  );
}
