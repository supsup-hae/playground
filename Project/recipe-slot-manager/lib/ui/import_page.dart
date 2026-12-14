import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/state_icon.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:flutter/services.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/file_pick.dart';
import 'package:recipe_slot_manager/import/fuji_makernote.dart';
import 'package:recipe_slot_manager/import/jpeg_exif.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/import/recipe_text_parser.dart';
import 'package:recipe_slot_manager/library/camera_save.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/ui/import_menu.dart';
import 'package:recipe_slot_manager/ui/import_parts.dart';
import 'package:recipe_slot_manager/ui/value_groups.dart';
import 'package:recipe_slot_manager/ui/discard_guard.dart';

enum _Ocr { empty, reading, done }

/// Import a recipe from a camera slot, a JPEG's EXIF or an image's text.
/// The left panel shows the source, the right the values that will be saved
/// (`design/canvas/ImportScreen.dc.html`). OCR lines and values point at each
/// other: picking one paints its partner.
class ImportPage extends StatefulWidget {
  const ImportPage({
    super.key,
    required this.library,
    required this.session,
    this.tools = const ImportTools(),
    this.dropped,
  });

  /// A file dropped on the recipe screen: the page opens already reading it.
  final DropDoneDetails? dropped;
  final LibraryStore library;
  final CameraSession session;
  final ImportTools tools;

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage>
    with SingleTickerProviderStateMixin {
  var _source = ImportSource.text;
  final _name = TextEditingController();
  final _nameFocus = FocusNode();

  /// True while a file is dragged over the screen.
  var _dragging = false;
  Map<String, double> _values = const {};

  /// Shown in the source panel when something stops the import.
  String? _notice;

  List<SlotSnapshot>? _slots;
  int? _slot;
  var _readingCamera = false;

  PickedFile? _photo;
  Uint8List? _thumbnail;

  var _ocr = _Ocr.empty;
  PickedFile? _image;
  RecipeTextRead? _read;
  int? _line;

  /// Bumped on every new read so a late OCR result for an older image is
  /// dropped.
  var _run = 0;

  var _saving = false;

  /// Drives the read values going into their rows one after another, each
  /// with the line it came from lit. See [_poured].
  late final _pour = AnimationController(vsync: this)..addListener(_onPour);

  /// How many of the read values are in their rows so far (top line first).
  /// Null when nothing is pouring: every value shows.
  int? _poured;

  /// Read values in the order of the lines they came from.
  List<String> get _pourOrder {
    final lineOf = _read?.lineOf ?? const <String, int>{};
    return [
      for (final key in _values.keys)
        if (lineOf.containsKey(key)) key,
    ]..sort((a, b) => lineOf[a]!.compareTo(lineOf[b]!));
  }

  void _onPour() {
    final order = _pourOrder;
    final poured = _pour.isCompleted
        ? null
        : (_pour.value * order.length).floor();
    if (poured == _poured) return;
    setState(() {
      _poured = poured;
      // The line being read is lit; the highlight goes when all are in.
      _line = poured == null || poured == 0
          ? null
          : _read?.lineOf[order[poured - 1]];
    });
  }

  /// Starts the values going in. With animations turned off they are all
  /// there at once.
  void _startPour() {
    final count = _pourOrder.length;
    final step = AppMotion.of(context, AppMotion.press);
    if (count == 0 || step == Duration.zero) return;
    _poured = 0;
    _pour
      ..duration = step * count
      ..forward(from: 0);
  }

  /// The values to show: while pouring, only those already in.
  Map<String, double> get _shown {
    final poured = _poured;
    if (poured == null) return _values;
    final waiting = _pourOrder.skip(poured).toSet();
    return {
      for (final MapEntry(:key, :value) in _values.entries)
        if (!waiting.contains(key)) key: value,
    };
  }

  /// Side by side from this width.
  static const _twoPanels = 820.0;

  /// Width of the sources and pick area before anything is read (N3).
  static const _pickWidth = 760.0;

  @override
  void initState() {
    super.initState();
    if (widget.dropped case final dropped?) {
      // After the first frame: reading it calls setState.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _drop(dropped);
      });
    }
  }

  @override
  void dispose() {
    _pour.dispose();
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  bool get _waiting => _source == ImportSource.text && _ocr != _Ocr.done;

  void _clear() {
    _run++;
    _values = const {};
    _notice = null;
    _name.clear();
    _slots = null;
    _slot = null;
    _photo = null;
    _thumbnail = null;
    _ocr = _Ocr.empty;
    _image = null;
    _read = null;
    _line = null;
    _pour.stop();
    _poured = null;
  }

  void _pickSource(ImportSource source) {
    if (source == _source) return;
    setState(() {
      _clear();
      _source = source;
    });
    if (source == ImportSource.cameraSlot) _readCamera();
  }

  static const _connectFirst = '카메라를 먼저 연결하세요';

  Future<void> _connect() async {
    await widget.session.connect();
    if (mounted && widget.session.connected) await _readCamera();
  }

  Future<void> _readCamera() async {
    // A read this page started is still running; its result will show.
    if (_readingCamera) return;
    final session = widget.session;
    setState(_clear);
    if (!session.connected) {
      return setState(() => _notice = _connectFirst);
    }
    // Reading while another job writes slots could make that job write the
    // wrong slot.
    if (session.busy) {
      return setState(() => _notice = '카메라 작업이 끝난 뒤 다시 시도하세요');
    }
    setState(() => _readingCamera = true);
    var slots = const <SlotSnapshot>[];
    final failure = await session.run('사용자 설정 읽기', () async {
      slots = await session.readSlots();
    });
    if (!mounted) return;
    setState(() {
      _readingCamera = false;
      if (_source != ImportSource.cameraSlot) return;
      _notice = failure;
      _slots = failure == null ? slots : null;
    });
  }

  void _pickSlot(SlotSnapshot slot) => setState(() {
    _slot = slot.slot;
    _name.text = slot.name;
    _values = acceptedValues(decodeSlot(slot));
  });

  /// What was picked, or null with the reason shown when it failed.
  Future<PickedFile?> _picked(Future<PickedFile?> Function() pick) async {
    try {
      return await pick();
    } on ImportException catch (e) {
      if (mounted) setState(() => _notice = e.message);
      return null;
    }
  }

  Future<void> _pickPhoto() async {
    final file = await _picked(widget.tools.pickJpeg);
    if (file == null || !mounted || _source != ImportSource.exif) return;
    try {
      final values = acceptedValues(
        decodeFujiRecipe(readFujiTags(readMakerNote(file.bytes))),
      );
      setState(() {
        _clear();
        _photo = file;
        _thumbnail = readExifThumbnail(file.bytes);
        _name.text = fitPresetName(file.name);
        _values = values;
        if (values.isEmpty) _notice = '사진에서 레시피 설정값을 찾지 못했습니다';
      });
    } on ImportException catch (e) {
      setState(() {
        _clear();
        _notice = e.message;
      });
    }
  }

  Future<void> _pickImage() async {
    final file = await _picked(widget.tools.pickImage);
    if (file == null || !mounted || _source != ImportSource.text) return;
    await _readImage(file);
  }

  Future<void> _paste() async {
    final PickedFile? file;
    try {
      file = await widget.tools.pasteImage();
    } on ImportException catch (e) {
      if (mounted) setState(() => _notice = e.message);
      return;
    }
    if (!mounted) return;
    if (file == null) {
      return setState(() => _notice = '클립보드에 이미지가 없습니다');
    }
    _pickSource(ImportSource.text);
    await _readImage(file);
  }

  Future<void> _drop(DropDoneDetails details) async {
    setState(() => _dragging = false);
    final item = details.files.firstOrNull;
    if (item == null) return;
    _pickSource(ImportSource.text);
    try {
      final file = await readDroppedImage(item);
      if (mounted) await _readImage(file);
    } on ImportException catch (e) {
      if (mounted) setState(() => _notice = e.message);
    }
  }

  /// ⌘V / Ctrl+V pastes an image, except while the name field has focus
  /// (there it pastes text as usual).
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final paste =
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.keyV &&
        (HardwareKeyboard.instance.isMetaPressed ||
            HardwareKeyboard.instance.isControlPressed);
    if (!paste || _nameFocus.hasFocus) return KeyEventResult.ignored;
    _paste();
    return KeyEventResult.handled;
  }

  /// Reads [file]'s text and the recipe values in it.
  Future<void> _readImage(PickedFile file) async {
    setState(() {
      _clear();
      _image = file;
      _ocr = _Ocr.reading;
    });
    final run = _run;
    List<String> lines;
    try {
      lines = await widget.tools.recognizeText(file.bytes);
    } on ImportException catch (e) {
      if (!mounted || run != _run) return;
      return setState(() {
        _clear();
        _notice = e.message;
      });
    }
    if (!mounted || run != _run) return;
    final read = parseRecipeLines(lines);
    final values = acceptedValues(read.values);
    setState(() {
      _ocr = _Ocr.done;
      _read = read;
      _values = values;
      // The image's own heading names the recipe better than the file.
      _name.text = fitPresetName(read.title ?? file.name);
      if (values.isEmpty) _notice = '이미지에서 레시피 설정값을 찾지 못했습니다';
      _startPour();
    });
  }

  /// Line each kept value was read from.
  Map<String, int> get _lineOf => {
    for (final MapEntry(:key, :value) in (_read?.lineOf ?? {}).entries)
      if (_values.containsKey(key)) key: value,
  };

  void _pickLine(int? line) =>
      setState(() => _line = line == _line ? null : line);

  /// Saves without making a copy: a recipe with the same values is kept as
  /// it is; from a camera slot, one with the same name gets a new version
  /// ([saveToLibrary]).
  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final LibrarySave saved;
    try {
      saved = await saveToLibrary(
        widget.library,
        name: _name.text,
        values: _values,
        source: _source,
        versionByName: _source == ImportSource.cameraSlot,
      );
    } on FileSystemException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _notice = '저장하지 못했습니다: ${e.message}';
        });
      }
      return;
    }
    if (!mounted) return;
    final navigator = Navigator.of(context)..pop();
    final versions = widget.library.versionsOf(saved.recipe.id).length;
    showSavePopup(
      navigator.overlay!.context,
      big: switch (saved.kind) {
        LibrarySaveKind.kept => saved.recipe.name,
        _ => 'v${versions == 0 ? 1 : versions}',
      },
      sans: saved.kind == LibrarySaveKind.kept,
      sweep: true,
      done: switch (saved.kind) {
        LibrarySaveKind.kept => '이미 있는 레시피',
        LibrarySaveKind.versioned => '새 버전으로 저장',
        LibrarySaveKind.created => '가져오기 완료',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DiscardGuard(
      dirty: _values.isNotEmpty || _name.text.trim().isNotEmpty,
      child: ShutterPage(
        body: SaveOfferer(
          offer: _values.isEmpty
              ? null
              : SaveOffer(
                  label: '레시피로 가져오기',
                  onSave: _waiting || _saving ? null : _save,
                  busy: _saving,
                  saved: _name.text.trim().isEmpty ? null : _name.text.trim(),
                ),
          child: _page(),
        ),
      ),
    );
  }

  Widget _page() {
    return Scaffold(
      body: SafeArea(
        child: Focus(
          autofocus: true,
          onKeyEvent: _onKey,
          child: DropTarget(
            onDragEntered: (_) => setState(() => _dragging = true),
            onDragExited: (_) => setState(() => _dragging = false),
            onDragDone: _drop,
            child: _body(),
          ),
        ),
      ),
    );
  }

  /// Nothing picked or read yet: only the sources and the pick area show,
  /// centred (N3); the value plates come once there is something to read.
  bool get _nothingYet => switch (_source) {
    ImportSource.cameraSlot => _slots == null && !_readingCamera,
    ImportSource.exif => _photo == null,
    ImportSource.text => _ocr == _Ocr.empty,
  };

  Widget _body() {
    final picking = _nothingYet;
    Widget column(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: children,
    );
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg + ShutterBar.insetOf(context),
      ),
      children: [
        const ScreenHeader('레시피 가져오기'),
        const SizedBox(height: AppSpacing.md),
        if (picking)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _pickWidth),
              child: column([
                SourceCards(source: _source, onPick: _pickSource),
                _origin(),
              ]),
            ),
          )
        else ...[
          SourceCards(source: _source, onPick: _pickSource),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              // The plates come in once there is something to read.
              final target = Reveal(child: _target());
              return constraints.maxWidth >= _twoPanels
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.md,
                      children: [
                        Expanded(child: _origin()),
                        Expanded(child: target),
                      ],
                    )
                  : column([_origin(), target]);
            },
          ),
        ],
      ],
    );
  }

  /// The source: C1–C7, the picked photo, or the image and its lines.
  Widget _origin() {
    final (title, again, onAgain) = switch (_source) {
      ImportSource.cameraSlot => (
        'C1–C7',
        '다시 불러오기',
        _readingCamera ? null : _readCamera,
      ),
      ImportSource.exif => (
        'PHOTO',
        '다른 사진',
        _photo == null ? null : _pickPhoto,
      ),
      ImportSource.text => (
        'TEXT',
        '다른 이미지',
        _ocr == _Ocr.empty ? null : () => setState(_clear),
      ),
    };
    return PlateCard(
      title: title,
      trailing: onAgain == null
          ? null
          : AppIconButton(
              look: IconButtonLook.plate,
              label: again,
              onPressed: onAgain,
              icon: Icon(
                _source == ImportSource.cameraSlot
                    ? AppIcons.arrowsClockwise
                    : AppIcons.x,
                size: 16,
              ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._originBody(),
          if (_notice case final notice?)
            OriginNotice(
              notice,
              action: notice == _connectFirst
                  ? StateIcon(
                      icon: AppIcons.plugs,
                      label: '연결',
                      onPressed: _connect,
                    )
                  : null,
            ),
        ],
      ),
    );
  }

  List<Widget> _originBody() => switch (_source) {
    ImportSource.cameraSlot => [
      if (_readingCamera)
        Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Center(
            child: DialSpinLoader(model: widget.session.model ?? '', size: 96),
          ),
        )
      else if (_slots case final slots?)
        CameraSlotList(slots: slots, picked: _slot, onPick: _pickSlot),
    ],
    ImportSource.exif => [
      if (_photo case final photo?)
        PickedPhoto(name: photo.name, thumbnail: _thumbnail)
      else
        FilePickArea(
          icon: AppIcons.image,
          pickLabel: '사진 고르기',
          onPick: _pickPhoto,
          formats: 'JPG',
        ),
    ],
    ImportSource.text => [
      switch ((_ocr, _image, _read)) {
        (_Ocr.reading, final image?, _) => OcrReading(
          name: image.name,
          bytes: image.bytes,
        ),
        (_Ocr.done, final image, final read?) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (image != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.sm,
                  AppSpacing.sm,
                  AppSpacing.sm,
                  0,
                ),
                child: Semantics(
                  container: true,
                  label: '고른 이미지',
                  image: true,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: SizedBox(
                      height: ImagePreview.height,
                      child: ImagePreview(bytes: image.bytes),
                    ),
                  ),
                ),
              ),
            OcrLines(
              lines: read.lines,
              valued: _lineOf.values.toSet(),
              picked: _line,
              onPick: _pickLine,
            ),
          ],
        ),
        _ => FilePickArea(
          icon: AppIcons.image,
          pickLabel: '이미지 고르기',
          onPick: _pickImage,
          formats: 'JPG   PNG   HEIC   WEBP',
          highlight: _dragging,
          // Second to picking: a text button beside it.
          extra: TextButton.icon(
            onPressed: _paste,
            icon: const MotionIcon(AppIcons.clipboardText, size: 18),
            label: Text(switch (defaultTargetPlatform) {
              TargetPlatform.macOS => '붙여 넣기  ⌘V',
              TargetPlatform.windows || TargetPlatform.linux => '붙여 넣기  Ctrl V',
              _ => '붙여 넣기',
            }),
          ),
        ),
      },
    ],
  };

  /// The values to save. Dimmed and untouchable until OCR has read the image.
  Widget _target() {
    final lineOf = _lineOf;
    final ocr = _source == ImportSource.text;
    final found = _waiting
        ? ''
        : ocr
        ? '${_read?.lines.length ?? 0}줄 중 ${lineOf.values.toSet().length}줄에서 '
              '설정값 ${_values.length}개 인식됨'
        : '설정값 ${_values.length}개 불러옴';
    return ExcludeFocus(
      excluding: _waiting,
      child: ExcludeSemantics(
        excluding: _waiting,
        child: IgnorePointer(
          ignoring: _waiting,
          child: AnimatedOpacity(
            opacity: _waiting ? 0.35 : 1,
            duration: AppMotion.of(context, AppMotion.fade),
            curve: AppMotion.ease,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.sm,
              children: [
                TextField(
                  controller: _name,
                  focusNode: _nameFocus,
                  maxLength: FujiProp.presetNameMaxLength,
                  decoration: const InputDecoration(labelText: '이름'),
                ),
                ValueGroups(
                  values: _shown,
                  highlighted: {
                    for (final MapEntry(:key, :value) in lineOf.entries)
                      if (value == _line) key,
                  },
                  onTap: ocr ? (id) => _pickLine(lineOf[id]) : null,
                  tappable: lineOf.keys.toSet(),
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [Text(found, style: importNumeric)],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
