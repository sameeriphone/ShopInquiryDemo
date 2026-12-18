import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/visit.dart';
import '../services/photo_storage.dart';
import '../services/visit_sync_service.dart';
import '../widgets/visit_photo_image.dart';

/// Form screen for logging a new shop visit (shop name, outcome, note, optional photo).
class LogVisitScreen extends StatefulWidget {
  const LogVisitScreen({
    super.key,
    required this.controller,
    this.photoStorage,
  });

  final VisitController controller;
  final PhotoStorage? photoStorage;

  @override
  State<LogVisitScreen> createState() => _LogVisitScreenState();
}

class _LogVisitScreenState extends State<LogVisitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopNameController = TextEditingController();
  final _noteController = TextEditingController();
  final _imagePicker = ImagePicker();

  VisitOutcome _selectedOutcome = VisitOutcome.orderPlaced;
  String? _photoPath;
  bool _isSaving = false;
  bool _isPickingPhoto = false;

  @override
  void dispose() {
    _shopNameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_isPickingPhoto) return;
    setState(() => _isPickingPhoto = true);

    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;

      final storage = widget.photoStorage ?? PhotoStorage();
      final savedPath = await storage.persistPickedPhoto(
        picked,
        widget.controller.generateVisitId(),
      );
      if (!mounted) return;
      setState(() => _photoPath = savedPath);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'Camera unavailable on this device. Try choosing a photo from files.'
                : 'Could not open photo picker.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isPickingPhoto = false);
      }
    }
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      await widget.controller.logVisit(
        shopName: _shopNameController.text,
        outcome: _selectedOutcome,
        note: _noteController.text,
        photoPath: _photoPath,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(
        title: const Text('Log Shop Visit'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionCard(
                        label: 'Shop Name',
                        requiredField: true,
                        child: TextFormField(
                          key: const Key('shop_name_field'),
                          controller: _shopNameController,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            hintText: 'e.g. Corner Mart, Bluebird Bakery',
                            prefixIcon: Icon(Icons.storefront_outlined),
                            border: OutlineInputBorder(),
                            filled: true,
                            fillColor: Color(0xFFF9FAFB),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter the shop name';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      _SectionCard(
                        label: 'Outcome',
                        requiredField: true,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: VisitOutcome.values.map((outcome) {
                            final selected = outcome == _selectedOutcome;
                            return ChoiceChip(
                              key: Key('outcome_${outcome.name}'),
                              selected: selected,
                              showCheckmark: false,
                              avatar: Icon(
                                outcome.icon,
                                size: 16,
                                color: selected
                                    ? outcome.foregroundColor
                                    : const Color(0xFF6B7280),
                              ),
                              label: Text(outcome.label),
                              labelStyle: TextStyle(
                                fontWeight:
                                    selected ? FontWeight.w700 : FontWeight.w500,
                                color: selected
                                    ? outcome.foregroundColor
                                    : const Color(0xFF374151),
                              ),
                              selectedColor: outcome.backgroundColor,
                              backgroundColor: const Color(0xFFF9FAFB),
                              side: BorderSide(
                                color: selected
                                    ? outcome.foregroundColor
                                    : const Color(0xFFE5E7EB),
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedOutcome = outcome),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _SectionCard(
                        label: 'Note',
                        child: TextFormField(
                          key: const Key('visit_note_field'),
                          controller: _noteController,
                          minLines: 3,
                          maxLines: 5,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText:
                                'Key takeaways, stock requests, next steps...',
                            border: OutlineInputBorder(),
                            filled: true,
                            fillColor: Color(0xFFF9FAFB),
                            alignLabelWithHint: true,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _SectionCard(
                        label: 'Shop Front Photo',
                        optionalBadge: true,
                        child: _photoPath == null
                            ? _PhotoPickerPrompt(
                                isLoading: _isPickingPhoto,
                                onTakePhoto: () =>
                                    _pickPhoto(ImageSource.camera),
                                onChoosePhoto: () =>
                                    _pickPhoto(ImageSource.gallery),
                              )
                            : _SelectedPhotoPreview(
                                photoPath: _photoPath!,
                                onRetake: () => _pickPhoto(ImageSource.gallery),
                                onRemove: () =>
                                    setState(() => _photoPath = null),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
                ),
                child: FilledButton.icon(
                  key: const Key('save_visit_button'),
                  onPressed: _isSaving ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: Text(
                    _isSaving ? 'Saving Visit...' : 'Save Visit',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.label,
    required this.child,
    this.requiredField = false,
    this.optionalBadge = false,
  });

  final String label;
  final Widget child;
  final bool requiredField;
  final bool optionalBadge;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1F2937),
                ),
              ),
              if (requiredField)
                const Text(
                  ' *',
                  style: TextStyle(color: Color(0xFFB91C1C), fontWeight: FontWeight.w700),
                ),
              if (optionalBadge) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Optional',
                    style: TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _PhotoPickerPrompt extends StatelessWidget {
  const _PhotoPickerPrompt({
    required this.isLoading,
    required this.onTakePhoto,
    required this.onChoosePhoto,
  });

  final bool isLoading;
  final VoidCallback onTakePhoto;
  final VoidCallback onChoosePhoto;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFD1D5DB)),
      ),
      child: Column(
        children: [
          const Icon(Icons.add_a_photo_outlined, size: 28, color: Color(0xFF6B7280)),
          const SizedBox(height: 8),
          const Text(
            'Attach a photo of the shop front',
            style: TextStyle(fontSize: 13, color: Color(0xFF4B5563)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: isLoading ? null : onTakePhoto,
                icon: const Icon(Icons.camera_alt_outlined, size: 18),
                label: const Text('Take Photo'),
              ),
              OutlinedButton.icon(
                onPressed: isLoading ? null : onChoosePhoto,
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Choose Photo'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SelectedPhotoPreview extends StatelessWidget {
  const _SelectedPhotoPreview({
    required this.photoPath,
    required this.onRetake,
    required this.onRemove,
  });

  final String photoPath;
  final VoidCallback onRetake;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: double.infinity,
            height: 180,
            child: VisitPhotoImage(photoPath: photoPath),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton.icon(
              onPressed: onRetake,
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: const Text('Replace'),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: onRemove,
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFB91C1C)),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Remove'),
            ),
          ],
        ),
      ],
    );
  }
}
