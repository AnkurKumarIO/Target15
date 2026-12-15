import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../constants/app_constants.dart';
import '../../core/supabase/supabase_client.dart';
import '../../models/post_model.dart';
import '../../providers/feed_provider.dart';

class CreateLostFoundPostScreen extends ConsumerStatefulWidget {
  const CreateLostFoundPostScreen({super.key});

  @override
  ConsumerState<CreateLostFoundPostScreen> createState() =>
      _CreateLostFoundPostScreenState();
}

class _CreateLostFoundPostScreenState
    extends ConsumerState<CreateLostFoundPostScreen> {
  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _handedInController = TextEditingController();
  final _contactController = TextEditingController();
  final List<XFile> _images = [];
  final Map<String, Uint8List> _imagePreviews = {};
  PostType _type = PostType.lost;
  String _category = AppConstants.categories.first;
  bool _isPickingImage = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _handedInController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _pickImages(ImageSource source) async {
    setState(() => _isPickingImage = true);
    try {
      final pickedImages = source == ImageSource.gallery
          ? await _imagePicker.pickMultiImage(
              imageQuality: 85,
              maxWidth: 1600,
              maxHeight: 1600,
            )
          : await _pickCameraImage();
      if (pickedImages.isEmpty) return;

      final previews = <String, Uint8List>{};
      for (final image in pickedImages) {
        previews[image.path] = await image.readAsBytes();
      }
      if (!mounted) return;
      setState(() {
        _images.addAll(pickedImages);
        _imagePreviews.addAll(previews);
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppErrorHandler.message(error,
                  'We couldn’t select these photos. Please try again.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  Future<List<XFile>> _pickCameraImage() async {
    final image = await _imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    return image == null ? [] : [image];
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;
    final user = ref.read(currentUserProvider);
    final email = user?.email ?? '';
    final name = email.isEmpty ? 'Campus member' : email.split('@').first;
    final baseLocation = _locationController.text.trim();
    final handedIn = _handedInController.text.trim();
    final finalLocation = (_type == PostType.found && handedIn.isNotEmpty)
        ? '$baseLocation (Handed in: $handedIn)'
        : baseLocation;

    final post = PostModel(
      id: 'post-${DateTime.now().microsecondsSinceEpoch}',
      userId: user?.id ?? 'demo-current-user',
      userName: name,
      type: _type,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _category,
      location: finalLocation,
      contactDetail: _contactController.text.trim().isEmpty
          ? null
          : _contactController.text.trim(),
      createdAt: DateTime.now(),
    );
    setState(() => _isSubmitting = true);
    try {
      final alerted = await ref
          .read(feedProvider.notifier)
          .createPost(post, images: _images);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      context.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(alerted
              ? 'Your post is now in the Lost & Found feed.'
              : 'Posted successfully. We couldn’t send the match alert.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppErrorHandler.message(error,
                'We couldn’t confirm publication. Check Lost & Found before posting again.',
                submission: true))),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create a post')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              CampusHeader(
                  icon: _type == PostType.lost
                      ? Icons.search
                      : Icons.inventory_2_outlined,
                  title: 'Lost & Found',
                  subtitle: _type == PostType.lost
                      ? 'Describe the item and where you last saw it.'
                      : 'Describe the item and where you found it.'),
              const SizedBox(height: 16),
              SegmentedButton<PostType>(
                segments: const [
                  ButtonSegment(
                      value: PostType.lost, label: Text('I lost something')),
                  ButtonSegment(
                      value: PostType.found, label: Text('I found something')),
                ],
                selected: {_type},
                onSelectionChanged: (selection) =>
                    setState(() => _type = selection.first),
                showSelectedIcon: false,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _titleController,
                maxLength: 70,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Item name'),
                validator: (value) => (value?.trim().isEmpty ?? true)
                    ? 'Enter an item name'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                minLines: 3,
                maxLines: 5,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Description'),
                validator: (value) => (value?.trim().isEmpty ?? true)
                    ? 'Add a short description'
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: AppConstants.categories
                    .map((value) =>
                        DropdownMenuItem(value: value, child: Text(value)))
                    .toList(),
                onChanged: (value) => setState(() => _category = value!),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _locationController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _type == PostType.found
                      ? 'Where was it found? *'
                      : 'Location where lost *',
                  hintText: _type == PostType.found
                      ? 'e.g. Central Library 2nd floor'
                      : 'e.g. Central Library entrance',
                ),
                validator: (value) => (value?.trim().isEmpty ?? true)
                    ? 'Enter where it was lost or found'
                    : null,
              ),
              if (_type == PostType.found) ...[
                const SizedBox(height: 16),
                TextFormField(
                  controller: _handedInController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Handed-in Location / Current Custody',
                    hintText:
                        'e.g. Main Security Cabin, Dept Office, with finder',
                    prefixIcon: Icon(Icons.shield_outlined),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _contactController,
                keyboardType: TextInputType.emailAddress,
                textCapitalization: TextCapitalization.none,
                decoration: const InputDecoration(
                  labelText: 'Contact phone or email (optional)',
                  hintText: 'e.g. +1 555 123 4567 or name@example.com',
                  prefixIcon: Icon(Icons.contact_phone_outlined),
                ),
                validator: (value) {
                  final contact = value?.trim() ?? '';
                  if (contact.isEmpty) return null;
                  final isEmail =
                      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(contact);
                  final isPhone =
                      RegExp(r'^\+?[0-9][0-9\s().-]{6,18}$').hasMatch(contact);
                  return isEmail || isPhone
                      ? null
                      : 'Enter a valid phone number or email address';
                },
              ),
              const SizedBox(height: 16),
              Text('Photos', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _isPickingImage
                        ? null
                        : () => _pickImages(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Camera'),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: _isPickingImage
                        ? null
                        : () => _pickImages(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery'),
                  ),
                  if (_isPickingImage) ...[
                    const SizedBox(width: 12),
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ],
                ],
              ),
              if (_images.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 88,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _images.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final image = _images[index];
                      return SizedBox(
                        width: 88,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                _imagePreviews[image.path]!,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 2,
                              right: 2,
                              child: IconButton.filledTonal(
                                tooltip: 'Remove photo',
                                onPressed: () => setState(() {
                                  _images.removeAt(index);
                                  _imagePreviews.remove(image.path);
                                }),
                                icon: const Icon(Icons.close, size: 16),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: _isSubmitting ? null : _submit,
                icon: const Icon(Icons.publish_outlined),
                label: Text(_isSubmitting ? 'Publishing...' : 'Publish post'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
