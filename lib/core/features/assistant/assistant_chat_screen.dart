import "package:bis_alazhar/app/theme_tokens.dart";
import "package:bis_alazhar/core/constants/app_strings.dart";
import "package:flutter/material.dart";
import "package:flutter_markdown/flutter_markdown.dart";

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
  });

  final String text;
  final bool isUser;
  final DateTime timestamp;
}

class _AssistantSessionCache {
  static final List<Map<String, dynamic>> chatHistory =
      <Map<String, dynamic>>[];
  static final List<_AssistantMessage> messages = <_AssistantMessage>[
    _AssistantMessage(
      text: AppStrings.assistantWelcome,
      isUser: false,
      timestamp: DateTime.now(),
    ),
  ];
}

class _AssistantChatScreenState extends State<AssistantChatScreen> {
  final AssistantApiService _service = AssistantApiService();
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<Map<String, dynamic>> _chatHistory =
      _AssistantSessionCache.chatHistory;
  final List<_AssistantMessage> _messages = _AssistantSessionCache.messages;

  bool _isSending = false;

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _isSending) {
      return;
    }

    final assistantTimestamp = DateTime.now();
    final userMessage = _AssistantMessage(
      text: text,
      isUser: true,
      timestamp: DateTime.now(),
    );
    final assistantPlaceholder = _AssistantMessage(
      text: "",
      isUser: false,
      timestamp: assistantTimestamp,
    );

    _inputController.clear();
    FocusScope.of(context).unfocus();

    setState(() {
      _messages.add(userMessage);
      _messages.add(assistantPlaceholder);
      _isSending = true;
    });
    final assistantIndex = _messages.length - 1;
    final streamedText = StringBuffer();
    _scrollToBottom();

    try {
      final recentHistory = _chatHistory.length <= 1
          ? List<Map<String, dynamic>>.from(_chatHistory)
          : List<Map<String, dynamic>>.from(
              _chatHistory.sublist(_chatHistory.length - 1),
            );

      final messages = <Map<String, dynamic>>[
        {"role": "system", "content": Endpoints.hfSystemPrompt},
        ...recentHistory,
        {"role": "user", "content": text},
      ];

      final answer = await _service.sendChat(
        messages: messages,
        temperature: 0.4,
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
          {"role": "user", "content": text},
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
    if (raw.contains("Network error")) {
      return "تعذر الاتصال بالخدمة الآن. تأكد من الإنترنت وحاول مرة أخرى.";
    }
    return "تعذر الوصول للمساعد الآن. حاول مرة أخرى.";
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(AppStrings.assistantTitle, style: TextStyle(color: isDark ? AppColors.textPrimary : colorScheme.onSurface)),
        iconTheme: IconThemeData(color: isDark ? AppColors.textPrimary : colorScheme.onSurface),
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
                  top: BorderSide(color: (isDark ? AppColors.textPrimary : colorScheme.onSurface).withAlpha(20)),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: InputDecoration(
                        hintText: AppStrings.typeYourQuestion,
                        hintStyle: TextStyle(
                          color: (isDark ? AppColors.textDisabled : colorScheme.onSurface).withAlpha(100),
                        ),
                        filled: true,
                        fillColor: isDark ? AppColors.secondaryBg1 : colorScheme.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: (isDark ? AppColors.textPrimary : colorScheme.onSurface).withAlpha(20)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      style: TextStyle(color: isDark ? AppColors.textPrimary : colorScheme.onSurface),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: colorScheme.primary,
                    shape: const CircleBorder(),
                    child: IconButton(
                      onPressed: _isSending ? null : _sendMessage,
                      icon: Icon(Icons.send_rounded, color: isDark ? AppColors.bgDeep : colorScheme.onPrimary),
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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDarkMode = theme.brightness == Brightness.dark;
    final alignment = message.isUser
        ? Alignment.centerRight
        : Alignment.centerLeft;
    final bubbleColor = message.isUser
        ? AppColors.primaryBlue
        : (isDarkMode ? AppColors.componentNavy : colorScheme.surface);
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
          gradient: (message.isUser || !isDarkMode) ? null : AppGradients.cardGradient,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: message.isUser
                ? colorScheme.onSurface.withAlpha(20)
                : (isDarkMode ? AppColors.border : colorScheme.onSurface.withAlpha(20)),
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(isDarkMode ? 40 : 15),
              blurRadius: 4,
              offset: const Offset(0, 2),
            )
          ],
        ),
        child: Directionality(
          textDirection: bubbleDirection,
          child: (!message.isUser && message.text.trim().isEmpty)
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primaryBlue,
                  ),
                )
              : message.isUser
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: SelectableText(
                        message.text,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          height: 1.35,
                        ),
                      ),
                    )
                  : MarkdownBody(
                      data: message.text,
                      selectable: true,
                      styleSheet: _aiMarkdownStyle(context),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = TextStyle(
      color: isDark ? AppColors.textPrimary : colorScheme.onSurface, 
      height: 1.55, 
      fontSize: 15,
    );

    return MarkdownStyleSheet(
      p: base,
      strong: base.copyWith(fontWeight: FontWeight.w700),
      em: base.copyWith(fontStyle: FontStyle.italic),
      listBullet: base.copyWith(fontSize: 14),
      h1: base.copyWith(fontSize: 19, fontWeight: FontWeight.w800),
      h2: base.copyWith(fontSize: 17, fontWeight: FontWeight.w800),
      h3: base.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
      code: TextStyle(
        color: colorScheme.primary,
        fontSize: 13.5,
        fontFamily: "monospace",
        height: 1.45,
      ),
      codeblockPadding: const EdgeInsets.all(10),
      codeblockDecoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: (isDark ? Colors.white : Colors.black).withAlpha(20)),
      ),
      blockquote: base.copyWith(color: (isDark ? AppColors.textSecondary : Colors.black).withAlpha(220)),
      blockquotePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      blockquoteDecoration: BoxDecoration(
        border: Border(
          right: BorderSide(
            color: AppColors.primaryBlue.withAlpha(210),
            width: 3,
          ),
        ),
      ),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(top: BorderSide(color: (isDark ? Colors.white : Colors.black).withAlpha(32))),
      ),
    );
  }
