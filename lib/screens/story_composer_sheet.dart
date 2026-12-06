import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';

import '../services/story_video_controller.dart';
import '../theme/app_theme.dart';

class StoryComposerSheet extends StatefulWidget {
  const StoryComposerSheet({super.key});

  @override
  State<StoryComposerSheet> createState() => _StoryComposerSheetState();
}

class _StoryComposerSheetState extends State<StoryComposerSheet> {
  static const _maxStoryBytes = 52428800;
  static const _maxVideoDuration = Duration(seconds: 60);

  final ImagePicker _picker = ImagePicker();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final TextEditingController _captionController = TextEditingController();
  String _mediaType = 'image';
  String _visibility = 'friends';
  Uint8List? _mediaBytes;
  String? _contentType;
  int? _durationSeconds;
  VideoPlayerController? _videoController;
  Uint8List? _audioBytes;
  String? _audioContentType;
  String? _audioName;
  bool _audioRightsConfirmed = false;
  bool _isPicking = false;
  String? _errorMessage;
  bool _isMuted = true;

  @override
  void dispose() {
    _videoController?.dispose();
    unawaited(_audioPlayer.dispose());
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickAudio() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.audio,
        allowedExtensions: ['mp3', 'm4a', 'aac', 'wav', 'ogg'],
      );
      if (file == null) return;

      final extension = (file.extension ?? '').toLowerCase();
      final contentType = switch (extension) {
        'mp3' => 'audio/mpeg',
        'm4a' => 'audio/mp4',
        'aac' => 'audio/aac',
        'wav' => 'audio/wav',
        'ogg' => 'audio/ogg',
        _ => null,
      };
      final bytes = await file.readAsBytes();
      if (contentType == null || bytes.isEmpty) {
        throw const FormatException('Choose a supported audio file.');
      }
      if (bytes.lengthInBytes > 10485760) {
        throw const FormatException('Soundtracks must be 10 MB or smaller.');
      }

      final path = file.path;
      final sourceUri = path == null
          ? Uri.dataFromBytes(bytes, mimeType: contentType)
          : kIsWeb
          ? Uri.parse(path)
          : Uri.file(path);
      await _audioPlayer.setAudioSource(AudioSource.uri(sourceUri));
      if (!mounted) return;
      setState(() {
        _audioBytes = bytes;
        _audioContentType = contentType;
        _audioName = file.name;
        _audioRightsConfirmed = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.toString());
    }
  }

  Future<void> _toggleAudioPreview() async {
    if (_audioPlayer.playing) {
      await _audioPlayer.pause();
    } else {
      unawaited(_audioPlayer.play());
    }
    if (mounted) setState(() {});
  }

  String? _contentTypeFor(XFile file, String mediaType) {
    final extension = file.name.split('.').last.toLowerCase();
    final detected =
        file.mimeType ??
        switch ((mediaType, extension)) {
          ('image', 'jpg' || 'jpeg') => 'image/jpeg',
          ('image', 'png') => 'image/png',
          ('image', 'webp') => 'image/webp',
          ('video', 'mp4') => 'video/mp4',
          ('video', 'mov') => 'video/quicktime',
          _ => null,
        };
    final allowed = mediaType == 'image'
        ? const {'image/jpeg', 'image/png', 'image/webp'}
        : const {'video/mp4', 'video/quicktime'};
    return allowed.contains(detected) ? detected : null;
  }

  Future<void> _pickMedia() async {
    if (_isPicking) return;
    setState(() {
      _isPicking = true;
      _errorMessage = null;
    });
    VideoPlayerController? nextVideoController;
    try {
      final file = _mediaType == 'image'
          ? await _picker.pickImage(
              source: ImageSource.gallery,
              maxWidth: 1920,
              maxHeight: 1920,
              imageQuality: 88,
            )
          : await _picker.pickVideo(
              source: ImageSource.gallery,
              maxDuration: _maxVideoDuration,
            );
      if (file == null) return;

      final contentType = _contentTypeFor(file, _mediaType);
      if (contentType == null) {
        throw FormatException(
          _mediaType == 'image'
              ? 'Choose a JPEG, PNG, or WebP photo.'
              : 'Choose an MP4 or MOV video.',
        );
      }
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.lengthInBytes > _maxStoryBytes) {
        throw const FormatException('Story media must be 50 MB or smaller.');
      }

      int? durationSeconds;
      if (_mediaType == 'video') {
        nextVideoController = createStoryVideoController(file.path);
        await nextVideoController.initialize();
        if (nextVideoController.value.duration > _maxVideoDuration) {
          throw const FormatException(
            'Story videos must be 60 seconds or less.',
          );
        }
        durationSeconds =
            (nextVideoController.value.duration.inMilliseconds / 1000).ceil();
        await nextVideoController.setLooping(true);
        await nextVideoController.setVolume(0);
      }

      if (!mounted) {
        await nextVideoController?.dispose();
        return;
      }
      await _videoController?.dispose();
      setState(() {
        _mediaBytes = bytes;
        _contentType = contentType;
        _durationSeconds = durationSeconds;
        _videoController = nextVideoController;
      });
      nextVideoController = null;
    } on Exception catch (error) {
      await nextVideoController?.dispose();
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  void _selectMediaType(String mediaType) {
    if (_mediaType == mediaType) return;
    _videoController?.dispose();
    setState(() {
      _mediaType = mediaType;
      _mediaBytes = null;
      _contentType = null;
      _durationSeconds = null;
      _videoController = null;
      _errorMessage = null;
    });
  }

  Future<void> _toggleVideo() async {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleMute() async {
    final controller = _videoController;
    if (controller == null) return;
    _isMuted = !_isMuted;
    await controller.setVolume(_isMuted ? 0 : 1);
    if (mounted) setState(() {});
  }

  void _submit() {
    final bytes = _mediaBytes;
    final contentType = _contentType;
    if (bytes == null || contentType == null) return;
    Navigator.pop(context, <String, Object?>{
      'mediaBytes': bytes,
      'mediaType': _mediaType,
      'contentType': contentType,
      'durationSeconds': _durationSeconds,
      'caption': _captionController.text.trim(),
      'visibility': _visibility,
      'audioBytes': _audioBytes,
      'audioContentType': _audioContentType,
      'audioRightsConfirmed': _audioRightsConfirmed,
    });
  }

  Widget _pill({
    required bool selected,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? Colors.white : scheme.onSurfaceVariant;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            gradient: selected ? AppColors.brandGradient : null,
            borderRadius: BorderRadius.circular(14),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.accent.withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toggleBar(List<Widget> pills) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(children: pills),
    );
  }

  Widget _buildStage(ThemeData theme) {
    final height = (MediaQuery.of(context).size.height * 0.36).clamp(
      180.0,
      380.0,
    );
    final hasMedia = _mediaBytes != null;
    Widget content;
    if (!hasMedia) {
      content = Center(
        child: _isPicking
            ? const CircularProgressIndicator()
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.brandGradient,
                    ),
                    child: Icon(
                      _mediaType == 'image'
                          ? Icons.add_photo_alternate_outlined
                          : Icons.video_call_outlined,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.tonalIcon(
                    onPressed: _pickMedia,
                    icon: Icon(
                      _mediaType == 'image'
                          ? Icons.photo_library_outlined
                          : Icons.video_library_outlined,
                      size: 18,
                    ),
                    label: Text(
                      _mediaType == 'image'
                          ? 'Choose photo'
                          : 'Choose video (up to 60 seconds)',
                    ),
                  ),
                ],
              ),
      );
    } else if (_mediaType == 'image') {
      content = Image.memory(
        _mediaBytes!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    } else {
      content = _buildVideoPreview(theme);
    }

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: hasMedia
            ? Colors.black
            : AppColors.accent.withValues(alpha: 0.06),
        border: hasMedia
            ? null
            : Border.all(color: AppColors.accent.withValues(alpha: 0.25)),
        boxShadow: hasMedia
            ? [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.25),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            content,
            if (hasMedia)
              Positioned(
                top: 10,
                right: 10,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Replace media',
                    onPressed: _isPicking ? null : _pickMedia,
                    icon: const Icon(Icons.sync, color: Colors.white, size: 20),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSoundtrackTile(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _audioBytes == null ? Icons.music_note : Icons.audiotrack,
                color: AppColors.accent,
                size: 20,
              ),
            ),
            title: Text(
              _audioName ?? 'Add your own soundtrack',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            trailing: _audioBytes == null
                ? IconButton(
                    tooltip: 'Choose soundtrack',
                    onPressed: _pickAudio,
                    icon: const Icon(Icons.add_circle, color: AppColors.accent),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: _audioPlayer.playing
                            ? 'Pause soundtrack preview'
                            : 'Preview soundtrack',
                        onPressed: _toggleAudioPreview,
                        icon: Icon(
                          _audioPlayer.playing ? Icons.pause : Icons.play_arrow,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove soundtrack',
                        onPressed: () async {
                          await _audioPlayer.stop();
                          if (!mounted) return;
                          setState(() {
                            _audioBytes = null;
                            _audioContentType = null;
                            _audioName = null;
                            _audioRightsConfirmed = false;
                          });
                        },
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
          ),
          if (_audioBytes != null)
            CheckboxListTile(
              value: _audioRightsConfirmed,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text(
                'I have the rights to use this audio.',
                maxLines: 2,
              ),
              onChanged: (value) =>
                  setState(() => _audioRightsConfirmed = value ?? false),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.92,
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Close story composer',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                  Expanded(
                    child: ShaderMask(
                      shaderCallback: (rect) =>
                          AppColors.brandGradient.createShader(rect),
                      child: const Text(
                        'Create story',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Share story',
                    onPressed: !_canShare ? null : _submit,
                    icon: Icon(
                      Icons.send_rounded,
                      color: _canShare
                          ? AppColors.accent
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _toggleBar([
                        _pill(
                          selected: _mediaType == 'image',
                          icon: Icons.photo_outlined,
                          label: 'Photo',
                          onTap: () => _selectMediaType('image'),
                        ),
                        _pill(
                          selected: _mediaType == 'video',
                          icon: Icons.videocam_outlined,
                          label: 'Video',
                          onTap: () => _selectMediaType('video'),
                        ),
                      ]),
                      const SizedBox(height: 14),
                      _buildStage(theme),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _errorMessage!,
                          style: TextStyle(color: theme.colorScheme.error),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextField(
                        controller: _captionController,
                        maxLength: 240,
                        minLines: 1,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          hintText: 'Add a caption',
                          counterText: '',
                          prefixIcon: Icon(Icons.short_text),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildSoundtrackTile(theme),
                      const SizedBox(height: 12),
                      _toggleBar([
                        _pill(
                          selected: _visibility == 'friends',
                          icon: Icons.people_outline,
                          label: 'Friends',
                          onTap: () => setState(() => _visibility = 'friends'),
                        ),
                        _pill(
                          selected: _visibility == 'public',
                          icon: Icons.public,
                          label: 'Public',
                          onTap: () => setState(() => _visibility = 'public'),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: !_canShare ? null : _submit,
                  icon: const Icon(Icons.send_rounded, size: 20),
                  label: Text(
                    _isPicking ? 'Preparing...' : 'Share for 24 hours',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.onAccent,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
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

  bool get _canShare =>
      _mediaBytes != null &&
      !_isPicking &&
      (_audioBytes == null || _audioRightsConfirmed);

  Widget _buildVideoPreview(ThemeData theme) {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return Stack(
      alignment: Alignment.center,
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: controller.value.size.width,
            height: controller.value.size.height,
            child: VideoPlayer(controller),
          ),
        ),
        Center(
          child: IconButton.filledTonal(
            tooltip: controller.value.isPlaying
                ? 'Pause preview'
                : 'Play preview',
            onPressed: _toggleVideo,
            icon: Icon(
              controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
            ),
          ),
        ),
        Positioned(
          right: 10,
          bottom: 10,
          child: IconButton.filledTonal(
            tooltip: _isMuted ? 'Unmute preview' : 'Mute preview',
            onPressed: _toggleMute,
            icon: Icon(_isMuted ? Icons.volume_off : Icons.volume_up),
          ),
        ),
      ],
    );
  }
}
