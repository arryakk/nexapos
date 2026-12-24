import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/formatters.dart';
import '../../models/chat_message.dart';
import '../common/signed_storage_image.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessageModel message;
  final bool isMine;
  final String? fallbackSenderName;

  const MessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    this.fallbackSenderName,
  });

  @override
  Widget build(BuildContext context) {
    final bubbleColor =
        isMine ? const Color(0xFF1D4ED8) : Colors.white;
    final textColor = isMine ? Colors.white : const Color(0xFF0F172A);
    final metaColor = isMine ? Colors.white70 : Colors.grey.shade500;
    final senderLabel = message.senderName ?? fallbackSenderName ?? '';

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isMine ? 16 : 4),
              bottomRight: Radius.circular(isMine ? 4 : 16),
            ),
            border: isMine ? null : Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment:
                isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              if (!isMine && senderLabel.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    senderLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.blue.shade700,
                    ),
                  ),
                ),
              if (message.attachmentUrl != null &&
                  message.attachmentUrl!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SignedStorageImage(
                      bucket: AppConstants.bucketChatAttachments,
                      pathOrUrl: message.attachmentUrl!,
                      width: 220,
                      height: 180,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              if (message.messageText.isNotEmpty)
                Text(
                  message.messageText,
                  style: TextStyle(
                    fontSize: 14,
                    color: textColor,
                    height: 1.35,
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Formatters.timeOnly(message.createdAt),
                    style: TextStyle(fontSize: 10, color: metaColor),
                  ),
                  if (isMine) ...[
                    const SizedBox(width: 4),
                    Icon(
                      message.isRead ? Icons.done_all : Icons.done,
                      size: 14,
                      color: message.isRead
                          ? Colors.lightBlueAccent.shade100
                          : Colors.white70,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
