import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/auth/campus_api_client.dart';
import '../../../core/config/app_theme.dart';
import '../../../core/widgets/kart_ui.dart';

class PickedProductPhoto {
  const PickedProductPhoto({required this.bytes, required this.contentType});

  final Uint8List bytes;
  final String contentType;
}

/// Picks a product photo from the gallery or camera, validates size/type,
/// uploads it through the authenticated backend, and stores the returned URL
/// in [imageUrlController].
class SupplierProductImageField extends StatefulWidget {
  const SupplierProductImageField({
    super.key,
    required this.imageUrlController,
    required this.enabled,
    required this.uploadImage,
    required this.onUploadingChanged,
    this.pickPhoto,
  });

  final TextEditingController imageUrlController;
  final bool enabled;
  final Future<String> Function(Uint8List bytes, String contentType)
  uploadImage;
  final ValueChanged<bool> onUploadingChanged;
  final Future<PickedProductPhoto?> Function(ImageSource source)? pickPhoto;

  static const int maxBytes = 5 * 1024 * 1024;

  @override
  State<SupplierProductImageField> createState() =>
      _SupplierProductImageFieldState();
}

class _SupplierProductImageFieldState extends State<SupplierProductImageField> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _previewBytes;
  bool _uploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.imageUrlController.addListener(_onUrlChanged);
  }

  @override
  void dispose() {
    widget.imageUrlController.removeListener(_onUrlChanged);
    super.dispose();
  }

  void _onUrlChanged() {
    if (mounted) setState(() {});
  }

  String? _inferContentType(XFile file) {
    final mime = file.mimeType?.trim().toLowerCase();
    if (mime == 'image/jpeg' || mime == 'image/jpg') return 'image/jpeg';
    if (mime == 'image/png') return 'image/png';
    if (mime == 'image/webp') return 'image/webp';
    final name = file.name.toLowerCase();
    if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.webp')) return 'image/webp';
    return null;
  }

  Future<PickedProductPhoto?> _defaultPick(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (file == null) return null;
    final contentType = _inferContentType(file);
    if (contentType == null) {
      throw const CampusApiException('Choose a JPEG, PNG, or WebP photo.');
    }
    return PickedProductPhoto(
      bytes: await file.readAsBytes(),
      contentType: contentType,
    );
  }

  Future<void> _chooseSource() async {
    if (!widget.enabled || _uploading) return;
    final hasImage =
        _previewBytes != null ||
        widget.imageUrlController.text.trim().isNotEmpty;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.pop(sheetContext, 'gallery'),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take photo'),
                onTap: () => Navigator.pop(sheetContext, 'camera'),
              ),
              if (hasImage)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: KartColors.danger,
                  ),
                  title: const Text(
                    'Remove photo',
                    style: TextStyle(color: KartColors.danger),
                  ),
                  onTap: () => Navigator.pop(sheetContext, 'remove'),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'remove') {
      setState(() {
        _previewBytes = null;
        _error = null;
      });
      widget.imageUrlController.clear();
      return;
    }
    await _pickAndUpload(
      choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
    );
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    setState(() => _error = null);
    try {
      final picked = await (widget.pickPhoto ?? _defaultPick)(source);
      if (!mounted || picked == null) return;
      if (picked.bytes.isEmpty) {
        setState(() => _error = 'Selected photo is empty.');
        return;
      }
      if (picked.bytes.lengthInBytes > SupplierProductImageField.maxBytes) {
        setState(() => _error = 'Photo must be 5 MB or smaller.');
        return;
      }
      if (!const {
        'image/jpeg',
        'image/png',
        'image/webp',
      }.contains(picked.contentType)) {
        setState(() => _error = 'Choose a JPEG, PNG, or WebP photo.');
        return;
      }

      setState(() => _uploading = true);
      widget.onUploadingChanged(true);
      final uploadedUrl = await widget.uploadImage(
        picked.bytes,
        picked.contentType,
      );
      if (!mounted) return;
      setState(() {
        _previewBytes = picked.bytes;
        _uploading = false;
        _error = null;
      });
      widget.imageUrlController.text = uploadedUrl;
      widget.onUploadingChanged(false);
      KartToast.success(context, 'Product photo uploaded.');
    } on CampusApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = error.message;
      });
      widget.onUploadingChanged(false);
    } catch (error) {
      debugPrint('CampusKart product photo upload failed: $error');
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = 'Unable to upload photo. Check your connection and try again.';
      });
      widget.onUploadingChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingUrl = widget.imageUrlController.text.trim();
    final hasPreview = _previewBytes != null || existingUrl.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: KartColors.surface,
            borderRadius: BorderRadius.circular(KartRadii.md),
            border: Border.all(color: KartColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 68,
                height: 68,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: KartColors.subtle,
                  borderRadius: BorderRadius.circular(KartRadii.sm),
                ),
                child: _buildPreview(existingUrl),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Product photo',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: KartColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _uploading
                          ? 'Uploading photo...'
                          : 'JPEG, PNG, or WebP up to 5 MB',
                      style: const TextStyle(
                        fontSize: 12,
                        color: KartColors.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 38,
                      child: OutlinedButton.icon(
                        onPressed: widget.enabled && !_uploading
                            ? _chooseSource
                            : null,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 17,
                        ),
                        label: Text(
                          hasPreview ? 'Change photo' : 'Upload photo',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_uploading) ...[
          const SizedBox(height: 6),
          const LinearProgressIndicator(
            minHeight: 2,
            semanticsLabel: 'Uploading product photo',
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          KartBanner(message: _error!, tone: KartTone.danger),
        ],
      ],
    );
  }

  Widget _buildPreview(String existingUrl) {
    if (_previewBytes != null) {
      return Image.memory(
        _previewBytes!,
        fit: BoxFit.cover,
        semanticLabel: 'Selected product photo',
      );
    }
    if (existingUrl.isNotEmpty) {
      return Image.network(
        existingUrl,
        fit: BoxFit.cover,
        semanticLabel: 'Current product photo',
        errorBuilder: (_, _, _) => const Center(
          child: Icon(
            Icons.broken_image_outlined,
            color: KartColors.muted,
            semanticLabel: 'Failed to load product photo',
          ),
        ),
      );
    }
    return const Icon(
      Icons.image_outlined,
      color: KartColors.muted,
      size: 26,
      semanticLabel: 'No product photo',
    );
  }
}
