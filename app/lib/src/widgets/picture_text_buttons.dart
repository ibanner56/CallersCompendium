import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/photo_capture.dart';
import '../data/text_recognition.dart';
import '../diagnostics/error_log.dart';
import '../theme/app_spacing.dart';

/// **From an image…** (#2327) and, where there is a camera, **Take a photo**
/// (#2328): reads a chosen picture's or a new photo's text on the device and
/// hands it to [onText], for the user to correct. The picture is read once and
/// released. Shared by the **Add figures from text** sheet and Import's
/// **From a photo of text…** sheet.
///
/// Builds nothing where the device has no text recognizer
/// ([TextRecognitionScope]).
class PictureTextButtons extends StatelessWidget {
  const PictureTextButtons({
    super.key,
    required this.keyPrefix,
    required this.onText,
  });

  /// Starts the key of each button and message, so a host's are its own.
  final String keyPrefix;

  /// Receives the text read, one line of text per line.
  final ValueChanged<String> onText;

  @override
  Widget build(BuildContext context) {
    final service = TextRecognitionScope.of(context);
    if (service == null) return const SizedBox.shrink();
    return _PictureTextReader(
      keyPrefix: keyPrefix,
      service: service,
      pickImage: TextRecognitionScope.pickerOf(context),
      camera: PhotoCaptureScope.of(context),
      onText: onText,
    );
  }
}

/// The working part of [PictureTextButtons], built only where the device has
/// a text recognizer.
class _PictureTextReader extends StatefulWidget {
  const _PictureTextReader({
    required this.keyPrefix,
    required this.service,
    required this.pickImage,
    required this.camera,
    required this.onText,
  });

  final String keyPrefix;
  final TextRecognitionService service;
  final Future<PickedRecognitionImage?> Function() pickImage;

  /// Null hides **Take a photo**.
  final PhotoCaptureService? camera;
  final ValueChanged<String> onText;

  @override
  State<_PictureTextReader> createState() => _PictureTextReaderState();
}

class _PictureTextReaderState extends State<_PictureTextReader> {
  /// Null until the device answers which languages it reads.
  TextRecognitionAvailability? _availability;
  List<String> _wanted = const [];

  /// The source being read, or null when none is.
  _ImageSource? _busy;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wanted = recognitionLanguagesFor(Localizations.localeOf(context));
    if (wanted.join(',') == _wanted.join(',')) return;
    _wanted = wanted;
    _availability = null;
    widget.service
        .availability(wanted)
        .onError<Object>((error, stack) {
          logCaughtErrorTypeOnly(
            error,
            stack,
            source: 'picture_text_buttons.availability',
          );
          return TextRecognitionAvailability.none;
        })
        .then((availability) {
          if (mounted && wanted == _wanted) {
            setState(() => _availability = availability);
          }
        });
  }

  /// The encoded picture from [source], or null when the user cancelled.
  Future<Uint8List?> _bytesFrom(_ImageSource source) async {
    switch (source) {
      case _ImageSource.file:
        return (await widget.pickImage())?.bytes;
      case _ImageSource.camera:
        try {
          return await widget.camera?.takePhoto(
            maxBytes: kMaxRecognitionImageBytes,
          );
        } on PhotoCaptureException catch (e) {
          // diagnostics: silent — an expected refusal, shown inline below
          switch (e.reason) {
            case PhotoCaptureFailure.tooLarge:
              throw const TextRecognitionException(
                TextRecognitionFailure.tooLarge,
              );
            case PhotoCaptureFailure.accessDenied:
              throw const _CameraOff();
            case PhotoCaptureFailure.noCamera:
              // As before the camera knew this failure: reading failed.
              throw const TextRecognitionException(
                TextRecognitionFailure.failed,
              );
          }
        }
    }
  }

  Future<void> _read(_ImageSource source) async {
    final availability = _availability;
    if (_busy != null || availability == null || !availability.isAvailable) {
      return;
    }
    setState(() {
      _busy = source;
      _error = null;
    });
    TextRecognitionFailure? failure;
    var cameraOff = false;
    try {
      final bytes = await _bytesFrom(source);
      if (bytes == null) return;
      await checkRecognitionImage(bytes);
      final text = await widget.service.recognize(
        bytes,
        languages: availability.languages,
      );
      if (!mounted) return;
      widget.onText(text);
    } on TextRecognitionException catch (e) {
      // diagnostics: silent — an expected refusal (size, no text, unreadable), shown inline below
      failure = e.reason;
    } on _CameraOff {
      // diagnostics: silent — camera access is off by the user's choice, shown inline below
      cameraOff = true;
    } on Object catch (e, stack) {
      // The picker, the file read or the engine failed in a way none of the
      // refusals above names: say reading failed rather than nothing.
      logCaughtErrorTypeOnly(e, stack, source: 'picture_text_buttons._read');
      failure = TextRecognitionFailure.failed;
    } finally {
      if (mounted) {
        setState(() {
          _busy = null;
          _error = cameraOff
              ? AppLocalizations.of(context).figureTextSheetCameraOff
              : failure == null
              ? null
              : _message(failure);
        });
      }
    }
  }

  String _message(TextRecognitionFailure reason) {
    final l10n = AppLocalizations.of(context);
    return switch (reason) {
      TextRecognitionFailure.tooLarge => l10n.figureTextSheetImageTooLarge(
        kMaxRecognitionImageBytes ~/ (1024 * 1024),
      ),
      TextRecognitionFailure.tooManyPixels =>
        l10n.figureTextSheetImageTooManyPixels,
      TextRecognitionFailure.unreadable => l10n.figureTextSheetImageUnreadable,
      TextRecognitionFailure.noText => l10n.figureTextSheetImageNoText,
      TextRecognitionFailure.failed => l10n.figureTextSheetImageFailed,
    };
  }

  Widget _sourceButton({
    required Key key,
    required _ImageSource source,
    required bool enabled,
    required IconData icon,
    required String label,
    required String busyLabel,
  }) {
    final busy = _busy == source;
    return OutlinedButton.icon(
      key: key,
      onPressed: enabled && _busy == null ? () => _read(source) : null,
      icon: busy
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icon),
      label: Text(busy ? busyLabel : label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final availability = _availability;
    if (availability == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final note = !availability.isAvailable
        ? l10n.figureTextSheetImageUnavailable
        : availability.languages.contains(_wanted.first)
        ? null
        : l10n.figureTextSheetImageEnglishOnly;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              if (widget.camera != null)
                _sourceButton(
                  key: ValueKey('${widget.keyPrefix}-take-photo'),
                  source: _ImageSource.camera,
                  enabled: availability.isAvailable,
                  icon: Icons.photo_camera_outlined,
                  label: l10n.figureTextSheetTakePhoto,
                  busyLabel: l10n.figureTextSheetReadingImage,
                ),
              _sourceButton(
                key: ValueKey('${widget.keyPrefix}-from-image'),
                source: _ImageSource.file,
                enabled: availability.isAvailable,
                icon: Icons.image_outlined,
                label: l10n.figureTextSheetFromImage,
                busyLabel: l10n.figureTextSheetReadingImage,
              ),
            ],
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                key: ValueKey('${widget.keyPrefix}-image-note'),
                note,
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  key: ValueKey('${widget.keyPrefix}-image-error'),
                  error,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Where a picture comes from.
enum _ImageSource { file, camera }

/// Camera access is off for the app, so no photo was taken.
class _CameraOff implements Exception {
  const _CameraOff();
}
