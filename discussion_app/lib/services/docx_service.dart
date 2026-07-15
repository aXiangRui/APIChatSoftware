import 'dart:io';
import 'package:docs_gee/docs_gee.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import '../models/conversation.dart';

class DocxService {
  /// Export conversation to a Word document
  /// Returns the file path of the generated document
  static Future<String> exportToDocx(Conversation conversation) async {
    final doc = Document(
      title: conversation.title,
      author: 'Discussion App',
    );

    // Title
    doc.addParagraph(
      Paragraph.heading(conversation.title, level: 1),
    );

    // Metadata
    final dateFormat = DateFormat('yyyy-MM-dd HH:mm:ss');
    doc.addParagraph(
      Paragraph.text('创建时间: ${dateFormat.format(conversation.createdAt)}'),
    );
    doc.addParagraph(
      Paragraph.text('最后更新: ${dateFormat.format(conversation.updatedAt)}'),
    );
    doc.addParagraph(Paragraph.text('消息数量: ${conversation.messages.length}条'));
    doc.addParagraph(Paragraph.text(''));

    // Separator line
    doc.addParagraph(Paragraph.text('─' * 50));

    // Messages
    for (final message in conversation.messages) {
      final timeStr = DateFormat('HH:mm:ss').format(message.timestamp);
      final roleLabel = message.role == 'user' ? '👤 用户' : '🤖 AI';
      final header = '$roleLabel ($timeStr)';

      doc.addParagraph(Paragraph.heading(header, level: 2));
      doc.addParagraph(Paragraph.text(''));
      doc.addParagraph(Paragraph.text(message.content));
      doc.addParagraph(Paragraph.text(''));
      doc.addParagraph(Paragraph.text('─' * 50));
    }

    // Footer
    doc.addParagraph(Paragraph.text(''));
    doc.addParagraph(
      Paragraph.text(
        '由 Discussion App 导出 — ${dateFormat.format(DateTime.now())}',
      ),
    );

    // Generate document bytes
    final bytes = DocxGenerator().generate(doc);

    // Save to file
    final directory = await getApplicationDocumentsDirectory();
    final downloadsDir = Directory('${directory.path}${Platform.pathSeparator}exports');
    if (!await downloadsDir.exists()) {
      await downloadsDir.create(recursive: true);
    }

    final safeTitle = conversation.title
        .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    final fileName =
        '${safeTitle}_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.docx';
    final filePath =
        '${downloadsDir.path}${Platform.pathSeparator}$fileName';

    await File(filePath).writeAsBytes(bytes);

    return filePath;
  }
}
