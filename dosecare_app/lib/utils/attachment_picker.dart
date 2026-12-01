import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/sheets/sheet_widgets.dart';
import 'toast.dart';

/// A file the user picked, ready to upload.
class PickedAttachment {
  final String name;
  final Uint8List bytes;
  const PickedAttachment(this.name, this.bytes);
}

const int maxAttachmentBytes = 10 * 1024 * 1024;

bool get _hasCamera => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// Asks where to get the file from (camera, gallery or files), then returns
/// it. Returns null if the user cancelled or the file is unusable (a friendly
/// message is shown in that case). Set [allowPdf] false for photos only.
Future<PickedAttachment?> pickAttachment(BuildContext context, {bool allowPdf = true}) async {
  final choice = await showDoseCareSheet<_Source>(
    context,
    (_) => SheetScaffold(
      title: 'Add a file',
      subtitle: allowPdf ? 'Photos and PDF files up to 10 MB.' : 'Photos up to 10 MB.',
      child: Column(
        children: [
          if (_hasCamera) _SourceTile(Icons.photo_camera_outlined, 'Take a photo', _Source.camera),
          _SourceTile(Icons.photo_library_outlined, 'Choose from gallery', _Source.gallery),
          if (allowPdf) _SourceTile(Icons.folder_open_rounded, 'Choose a file (PDF or image)', _Source.files),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return null;

  try {
    PickedAttachment? picked;
    if (choice == _Source.files) {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'gif'],
        withData: true,
      );
      final file = (result == null || result.files.isEmpty) ? null : result.files.first;
      if (file != null && file.bytes != null) picked = PickedAttachment(file.name, file.bytes!);
    } else {
      final image = await ImagePicker().pickImage(
        source: choice == _Source.camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 2400,
        imageQuality: 85,
      );
      if (image != null) picked = PickedAttachment(image.name, await image.readAsBytes());
    }
    if (picked == null) return null;
    if (picked.bytes.length > maxAttachmentBytes) {
      if (context.mounted) showToast(context, 'That file is larger than 10 MB. Please choose a smaller one.', error: true);
      return null;
    }
    return picked;
  } catch (e) {
    if (kDebugMode) debugPrint('[attachment_picker] $e');
    if (context.mounted) {
      showToast(context, "We couldn't open that file. Please try another one.", error: true);
    }
    return null;
  }
}

enum _Source { camera, gallery, files }

class _SourceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final _Source source;
  const _SourceTile(this.icon, this.label, this.source);

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: () => Navigator.of(context).pop(source),
      leading: Container(
        width: 42,
        height: 42,
        decoration: const BoxDecoration(color: AppColors.popcornDeep, shape: BoxShape.circle),
        child: Icon(icon, color: AppColors.plum, size: 21),
      ),
      title: Text(label, style: AppTextStyles.jakarta(size: 15, color: AppColors.plum)),
    );
  }
}
