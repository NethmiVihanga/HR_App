import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../data/models/app_user.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/avatar_cache.dart';
import '../../../data/services/hr_api.dart';
import '../../../state/auth_controller.dart';
import '../../widgets/kit.dart';

/// The big profile picture with a camera badge (like WhatsApp). Tap it to
/// take a photo, choose one from the gallery, or remove it.
class EditableProfilePhoto extends StatefulWidget {
  const EditableProfilePhoto({super.key, required this.user, this.size = 76});

  final AppUser user;
  final double size;

  @override
  State<EditableProfilePhoto> createState() => _EditableProfilePhotoState();
}

class _EditableProfilePhotoState extends State<EditableProfilePhoto> {
  bool _busy = false;

  Future<void> _choose() async {
    final hasPhoto = widget.user.avatarVersion != null;
    final source = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 0, 8, 12),
                child: Text(
                  'Profile photo',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
              ),
              _Option(
                icon: AppIcons.camera,
                label: 'Take a photo',
                color: AppColors.blue,
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              _Option(
                icon: AppIcons.gallery,
                label: 'Choose from gallery',
                color: AppColors.green,
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              if (hasPhoto)
                _Option(
                  icon: AppIcons.delete,
                  label: 'Remove photo',
                  color: AppColors.error,
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    if (source == 'remove') return _remove();
    await _pick(source == 'camera' ? ImageSource.camera : ImageSource.gallery);
  }

  Future<void> _pick(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1200,
      imageQuality: 90,
      preferredCameraDevice: CameraDevice.front,
    );
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final square = await compute(squarePhoto, await picked.readAsBytes());
      if (square == null) throw const ApiException('That file is not a photo.');
      if (!mounted) return;
      final user = await context.read<HrApi>().uploadAvatar(square);
      if (!mounted) return;
      context.read<AvatarCache>().put(user.id, square);
      context.read<AuthController>().setUser(user);
      showSnack(context, 'Profile photo updated');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    setState(() => _busy = true);
    try {
      final user = await context.read<HrApi>().removeAvatar();
      if (!mounted) return;
      context.read<AvatarCache>().put(user.id, null);
      context.read<AuthController>().setUser(user);
      showSnack(context, 'Profile photo removed');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    return Semantics(
      button: true,
      label: 'Change profile photo',
      child: GestureDetector(
        onTap: _busy ? null : _choose,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white70, width: 3),
              ),
              child: Avatar(
                u.initials,
                size: widget.size,
                seed: u.id,
                userId: u.id,
              ),
            ),
            if (_busy)
              Positioned.fill(
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black38,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.green,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(
                  AppIcons.camera,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    leading: Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, color: color),
    ),
    title: Text(
      label,
      style: const TextStyle(fontWeight: FontWeight.w600),
    ),
  );
}

/// Centre-crops a photo to a square, turns it upright and shrinks it to
/// 320 px JPEG (a few tens of KB), ready to upload. Runs off the UI thread.
Uint8List? squarePhoto(Uint8List raw) {
  final decoded = img.decodeImage(raw);
  if (decoded == null) return null;
  final upright = img.bakeOrientation(decoded);
  final side = math.min(upright.width, upright.height);
  final square = img.copyCrop(
    upright,
    x: (upright.width - side) ~/ 2,
    y: (upright.height - side) ~/ 2,
    width: side,
    height: side,
  );
  final small = img.copyResize(
    square,
    width: 320,
    height: 320,
    interpolation: img.Interpolation.average,
  );
  return Uint8List.fromList(img.encodeJpg(small, quality: 82));
}
