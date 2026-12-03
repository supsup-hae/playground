import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/film_canister.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/recipe_history.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/delete_with_undo.dart';
import 'package:recipe_slot_manager/ui/discard_guard.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/put_in_slot.dart';
import 'package:recipe_slot_manager/ui/recipe_color_picker.dart';
import 'package:recipe_slot_manager/ui/recipe_photos_plate.dart';
import 'package:recipe_slot_manager/ui/settings_plates.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// A recipe editor as its own page (phones, and from photo detail or import):
/// a back button over [RecipeEditor]. Saving or deleting closes the page;
/// going back with edits not saved asks first.
class RecipeEditorPage extends StatefulWidget {
  const RecipeEditorPage({
    super.key,
    required this.library,
    required this.recipe,
    required this.isNew,
    this.note,
    this.photos,
    this.shot,
    this.onShowPhotos,
    this.session,
  });

  final LibraryStore library;
  final Recipe recipe;
  final bool isNew;
  final CameraSession? session;
  final String? note;
  final PhotosSetup? photos;
  final List<IndexedPhoto>? shot;
  final ValueChanged<String>? onShowPhotos;

  /// The side column for VERSIONS and PHOTOS on very wide windows.
  static const asideWidth = 360.0;

  @override
  State<RecipeEditorPage> createState() => _RecipeEditorPageState();
}

class _RecipeEditorPageState extends State<RecipeEditorPage> {
  final _dirty = ValueNotifier(false);

  @override
  void dispose() {
    _dirty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: _dirty,
      builder: (context, dirty, child) =>
          DiscardGuard(dirty: dirty, child: child!),
      child: ShutterPage(
        body: SafeArea(
          child: RecipeEditor(
            library: widget.library,
            recipe: widget.recipe,
            isNew: widget.isNew,
            note: widget.note,
            photos: widget.photos,
            shot: widget.shot,
            onShowPhotos: widget.onShowPhotos,
            session: widget.session,
            dirty: _dirty,
            onBack: () => unawaited(Navigator.of(context).maybePop()),
            onSaved: (_) => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
  }
}

/// Edits one recipe (Figma 28:2 right side, 98:56954): version and name,
/// changed values, save, the FILM / WHITE BALANCE / TONE plates, VERSIONS and
/// the photos shot with it. A field without a value keeps the camera's.
/// Fields that mean nothing for the film or WB are hidden and not saved.
class RecipeEditor extends StatefulWidget {
  const RecipeEditor({
    super.key,
    required this.library,
    required this.recipe,
    required this.isNew,
    required this.onSaved,
    this.note,
    this.photos,
    this.shot,
    this.dirty,
    this.onShowPhotos,
    this.onBack,
    this.session,
  });

  /// With it the header offers to put these values straight into a slot.
  final CameraSession? session;
  final LibraryStore library;
  final Recipe recipe;
  final bool isNew;

  /// Called with the saved recipe. A page closes itself here.
  final ValueChanged<Recipe> onSaved;

  /// Where the recipe came from and how many values were read (imports).
  final String? note;

  /// Thumbnails and places for the PHOTOS plate.
  final PhotosSetup? photos;

  /// Photos shot with the recipe, newest first. With [photos] it shows the
  /// PHOTOS plate.
  final List<IndexedPhoto>? shot;

  /// Set to whether there are edits not saved yet.
  final ValueNotifier<bool>? dirty;

  /// Opens the photos tab filtered to the recipe id.
  final ValueChanged<String>? onShowPhotos;

  /// Shows "← 레시피 목록" when the editor is a page of its own.
  final VoidCallback? onBack;

  @override
  State<RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends State<RecipeEditor> {
  late final _name = TextEditingController(text: widget.recipe.name);
  late final _tags = TextEditingController(
    text: widget.recipe.tags.map((t) => '#$t').join(' '),
  );
  late final _values = Map<String, double>.of(widget.recipe.values);
  final _picked = <String, String>{};

  /// The picked colour (P1); null uses the film's.
  late int? _color = widget.recipe.color;

  /// Saved versions, oldest first. A save re-keys the editor, so read once.
  late final _versions = widget.isNew
      ? const <RecipeVersion>[]
      : widget.library.versionsOf(widget.recipe.id);

  /// Index into [_versions] of the older version loaded, or null.
  int? _viewing;

  /// The value plates are built one frame after the head. Built together
  /// they made the first frame long enough to hold the page's opening
  /// motion back; this way the page moves at once and the plates rise in.
  var _platesReady = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _platesReady = true);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _tags.dispose();
    super.dispose();
  }

  String get _savedName {
    final name = _name.text.trim();
    return name.isEmpty ? widget.recipe.name : name;
  }

  List<String> get _savedTags => [
    ...{
      for (final tag in _tags.text.split(RegExp(r'[\s,]+')))
        if (tag.replaceFirst(RegExp('^#+'), '') case final t when t.isNotEmpty)
          t,
    },
  ];

  bool get _dirty =>
      _savedName != widget.recipe.name ||
      _color != widget.recipe.color ||
      !listEquals(_savedTags, widget.recipe.tags) ||
      !mapEquals(_savedValues, widget.recipe.values);

  /// Tells [RecipeEditor.dirty] whether anything differs from the recipe.
  void _markDirty() => widget.dirty?.value = _dirty;

  /// Values to save: fields that mean nothing for the film/WB are dropped.
  Map<String, double> get _savedValues => {
    for (final MapEntry(:key, :value) in _values.entries)
      if (isApplicable(fieldById[key]!, _values)) key: value,
  };

  /// Saving adds a version only when name or values differ from the last.
  String get _saveLabel {
    final last = _versions.lastOrNull;
    if (widget.isNew ||
        last == null ||
        (last.name == _savedName && mapEquals(last.values, _savedValues))) {
      return '저장';
    }
    return 'v${_versions.length + 1} 저장';
  }

  /// What differs from the saved recipe, name first.
  List<SlotChange> get _changes {
    final saved = widget.recipe.values;
    final now = _savedValues;
    String shown(RecipeField f, double? v) => v == null ? '—' : f.display(v);
    return [
      if (!widget.isNew && _savedName != widget.recipe.name)
        (field: null, before: widget.recipe.name, after: _savedName),
      for (final field in recipeFields)
        if (saved[field.id] != now[field.id])
          (
            field: field,
            before: shown(field, saved[field.id]),
            after: shown(field, now[field.id]),
          ),
    ];
  }

  void _load(int index) => setState(() {
    final version = _versions[index];
    _viewing = index == _versions.length - 1 ? null : index;
    _name.text = version.name;
    _values
      ..clear()
      ..addAll(version.values);
    _markDirty();
  });

  void _set(RecipeField field, double? value) => setState(() {
    if (value == null) {
      _values.remove(field.id);
    } else {
      _values[field.id] = value;
    }
    _markDirty();
  });

  /// A save is running; pressing again does nothing.
  var _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    // Taken before the await: the save rebuilds the list, which may replace
    // this editor before it returns.
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final onSaved = widget.onSaved;
    final dirty = widget.dirty;
    final done = widget.isNew ? '저장' : '수정 완료';
    setState(() => _saving = true);
    final Recipe saved;
    try {
      saved = await widget.library.saveRecipe(
        widget.recipe.copyWith(
          name: _savedName,
          tags: _savedTags,
          values: _savedValues,
          color: _color,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
    } on FileSystemException catch (e) {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(content: Text('저장하지 못했습니다: ${e.message}')),
      );
      return;
    }
    // A save that adds no version keeps this editor.
    if (mounted) setState(() => _saving = false);
    dirty?.value = false;
    onSaved(saved);
    if (!navigator.mounted) return;
    // A recipe fits any slot, so every C1–C7 dot lights in turn.
    showSavePopup(
      navigator.overlay!.context,
      big: saved.name,
      sans: true,
      sweep: true,
      done: done,
    );
  }

  Future<void> _delete() => deleteWithUndo(
    context,
    name: widget.recipe.name,
    close: widget.onBack != null,
    delete: () => widget.library.deleteRecipe(widget.recipe.id),
    restore: () => widget.library.restoreRecipe(widget.recipe.id),
  );

  @override
  Widget build(BuildContext context) {
    final changes = _changes;
    final compact = AppBreakpoints.isCompact(context);
    final save = FilledButton(
      onPressed: _saving ? null : _save,
      child: Text(_saveLabel),
    );
    // Under the shell the shutter above the bottom bar saves instead.
    final ownSave = ShutterScope.maybeOf(context) == null;
    final extras = [
      if (_versions.isNotEmpty)
        _VersionList(versions: _versions, viewing: _viewing, onPick: _load),
      if ((widget.photos, widget.shot) case (final photos?, final shot?)
          when !widget.isNew)
        RecipePhotosPlate(
          photos: shot,
          setup: photos,
          library: widget.library,
          onShowAll: switch (widget.onShowPhotos) {
            final show? => () => show(widget.recipe.id),
            null => null,
          },
        ),
    ];
    final beside =
        !compact && extras.isNotEmpty && AppBreakpoints.hasSideColumn(context);
    final list = ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + ShutterBar.insetOf(context),
      ),
      children: [
        _header(changes, compact || !ownSave ? null : save),
        if (widget.note case final note?)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              note,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        if (_platesReady)
          Reveal(
            child: SettingsPlates(
              values: _values,
              camera: widget.recipe.values,
              picked: _picked,
              rowKey: (id) => ValueKey('row-$id'),
              onPick: (plate, id) => setState(() => _picked[plate] = id),
              onChanged: _set,
              onClear: (field) => _set(field, null),
            ),
          ),
        if (extras.isNotEmpty && !beside) ...[
          const SizedBox(height: AppSpacing.sm),
          _Extras(children: extras),
        ],
      ],
    );
    // Large windows: the plates are fitted to the height, so the page does
    // not scroll (2026-12-02). Extras that would sit under the plates keep
    // the scrolling list.
    final fitted = !compact;
    // Without a side column the versions and photos open from the head
    // instead of sitting under the plates.
    final folded = fitted && !beside && extras.isNotEmpty;
    final main = !fitted
        ? list
        : Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(
                  changes,
                  !ownSave ? null : save,
                  tools: folded ? _folded(extras) : const [],
                ),
                if (widget.note case final note?)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      note,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                Expanded(
                  child: !_platesReady
                      ? const SizedBox.shrink()
                      : Reveal(
                          child: SettingsPlates(
                            fit: true,
                            // The shutter strip is clear at its top, so
                            // the plates may end right where it starts.
                            bottomInset: math.max(
                              AppSpacing.md,
                              ShutterBar.insetOf(context),
                            ),
                            values: _values,
                            camera: widget.recipe.values,
                            picked: _picked,
                            rowKey: (id) => ValueKey('row-$id'),
                            onPick: (plate, id) =>
                                setState(() => _picked[plate] = id),
                            onChanged: _set,
                            onClear: (field) => _set(field, null),
                          ),
                        ),
                ),
              ],
            ),
          );
    final body = beside
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: main),
              SizedBox(
                width: RecipeEditorPage.asideWidth,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    0,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md + ShutterBar.insetOf(context),
                  ),
                  children: [
                    for (final (i, extra) in extras.indexed) ...[
                      if (i > 0) const SizedBox(height: AppSpacing.sm),
                      extra,
                    ],
                  ],
                ),
              ),
            ],
          )
        : main;
    // Something new to save puts the shutter above the bottom bar.
    final offered = SaveOfferer(
      offer: widget.isNew || _dirty
          ? SaveOffer(
              label: _saveLabel,
              onSave: _saving ? null : _save,
              busy: _saving,
              saved: _savedName,
            )
          : null,
      child: body,
    );
    if (!compact || !ownSave) return offered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: offered),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: save,
        ),
      ],
    );
  }

  /// For each set holding this recipe: its C1–C7 colours with this recipe's
  /// slots in the colour being picked.
  List<List<Color?> Function(Color)> _colorPreview() => [
    for (final loadout in widget.library.loadouts)
      if (loadout.slots.contains(widget.recipe.id))
        (picked) => [
          for (final (i, recipe) in widget.library.slotRecipes(loadout).indexed)
            loadout.slots[i] == widget.recipe.id ? picked : filmColor(recipe),
        ],
  ];

  /// `v3  CAFE-ETERNA / Eterna · #카페 #실내`, the changed values, delete and
  /// [save] (on phones the save button sits at the bottom instead).
  /// The versions and photos as buttons in the head, each opening its
  /// plate in a sheet.
  List<Widget> _folded(List<Widget> extras) => [
    if (_versions.isNotEmpty)
      AppIconButton(
        key: const ValueKey('recipe-versions'),
        label: '버전 ${_versions.length}개',
        count: _versions.length,
        onPressed: () => _sheet(
          _VersionList(
            versions: _versions,
            viewing: _viewing,
            onPick: (i) {
              Navigator.of(context).pop();
              _load(i);
            },
          ),
        ),
        icon: const MotionIcon(AppIcons.clockCounterClockwise),
      ),
    if (extras.whereType<RecipePhotosPlate>().firstOrNull case final plate?)
      AppIconButton(
        key: const ValueKey('recipe-photos'),
        label: '이 레시피로 찍은 사진 ${widget.shot?.length ?? 0}장',
        count: widget.shot?.length ?? 0,
        onPressed: () => _sheet(plate),
        icon: const MotionIcon(AppIcons.images),
      ),
  ];

  void _sheet(Widget plate) => showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [plate],
      ),
    ),
  );

  Widget _header(
    List<SlotChange> changes,
    Widget? save, {
    List<Widget> tools = const [],
  }) {
    final film = filmOf(_values);
    final version = widget.isNew
        ? null
        : 'v${_viewing == null ? _versions.length : _viewing! + 1}';
    final title = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Back sits beside the name itself; no title of its own above it.
        if (widget.onBack case final back?) ...[
          BackTile(label: '레시피 목록으로', onPressed: back),
          const SizedBox(width: AppSpacing.md),
        ],
        if (version != null && _versions.isNotEmpty) ...[
          Text(
            version,
            style: AppType.dialValue.copyWith(color: AppColors.accent),
          ),
          const SizedBox(width: AppSpacing.md),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 4, right: AppSpacing.sm),
          child: RecipeColorDot(
            color: _color,
            fallback: filmDefaultColor(_values),
            recipeName: _savedName,
            preview: _colorPreview(),
            onChanged: (color) => setState(() {
              _color = color;
              _markDirty();
            }),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const ValueKey('recipe-name'),
                controller: _name,
                maxLength: FujiProp.presetNameMaxLength,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  counterText: '',
                  hintText: '이름',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (_) => setState(_markDirty),
              ),
              Row(
                children: [
                  if (film.isNotEmpty)
                    Flexible(
                      child: Text(
                        '$film · ',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('recipe-tags'),
                      controller: _tags,
                      onChanged: (_) => setState(_markDirty),
                      style: const TextStyle(color: AppColors.textMuted),
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: '#태그',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        ...tools,
        if (widget.session case final session?)
          AppIconButton(
            key: const ValueKey('recipe-put-in-slot'),
            label: '카메라에 저장',
            onPressed: _values.isEmpty
                ? null
                : () => putInSlot(
                    context,
                    session,
                    name: _name.text,
                    values: _values,
                  ),
            icon: const MotionIcon(AppIcons.camera),
          ),
        if (!widget.isNew)
          AppIconButton(
            label: '삭제',
            onPressed: _delete,
            icon: const MotionIcon(AppIcons.trash),
          ),
        ?save,
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title,
        if (changes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              ChangeChip(text: changeText(changes.first), onTap: () {}),
              if (changes.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    '+${changes.length - 1}',
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Versions, newest first. Each row shows what changed from the version
/// before it; the current version has a red dot. Tap a row to load it.
class _VersionList extends StatelessWidget {
  const _VersionList({
    required this.versions,
    required this.viewing,
    required this.onPick,
  });

  final List<RecipeVersion> versions;
  final int? viewing;
  final ValueChanged<int> onPick;

  static const _numeric = TextStyle(
    fontFamily: AppType.dialFamily,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
  );

  @override
  Widget build(BuildContext context) {
    return PlateCard(
      title: 'VERSIONS',
      child: Column(
        children: [
          for (var i = versions.length - 1; i >= 0; i--)
            _row(context, i, i == 0 ? const [] : _changes(i)),
        ],
      ),
    );
  }

  /// (label, before, after) from the version before [i] to [i].
  List<(String, String, String)> _changes(int i) {
    final (prev, cur) = (versions[i - 1], versions[i]);
    String shown(RecipeField f, double? v) => v == null ? '—' : f.display(v);
    return [
      if (prev.name != cur.name) ('NAME', prev.name, cur.name),
      for (final f in recipeFields)
        if (prev.values[f.id] != cur.values[f.id])
          (
            f.englishLabel.toUpperCase(),
            shown(f, prev.values[f.id]),
            shown(f, cur.values[f.id]),
          ),
    ];
  }

  Widget _row(
    BuildContext context,
    int i,
    List<(String, String, String)> changes,
  ) {
    final picked = viewing == i;
    final current = i == versions.length - 1;
    final first = changes.firstOrNull;
    final at = formatMonthDayTime(versions[i].savedAt.toLocal());
    return Semantics(
      button: true,
      selected: picked,
      label: [
        'v${i + 1}',
        at,
        if (first != null) '${first.$1} ${first.$2} → ${first.$3}',
        if (current) '현재 버전',
      ].join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onPick(i),
        child: Container(
          constraints: BoxConstraints(
            minHeight: AppBreakpoints.tapHeight(context, 40),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: picked ? AppColors.selectedTint : null,
            border: Border(
              top: const BorderSide(color: AppColors.divider),
              left: BorderSide(
                color: picked ? AppColors.accent : Colors.transparent,
                width: 4,
              ),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 34,
                child: Text(
                  'v${i + 1}',
                  style: AppType.dialValue.copyWith(
                    fontSize: 18,
                    color: picked
                        ? AppColors.onChip
                        : current
                        ? AppColors.accent
                        : AppColors.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(at, style: _numeric.copyWith(color: AppColors.textMuted)),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  first == null
                      ? ''
                      : '${first.$1}   ${first.$2} → ${first.$3}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _numeric,
                ),
              ),
              if (changes.length > 1)
                Text(
                  '+${changes.length - 1}',
                  style: _numeric.copyWith(color: AppColors.textMuted),
                ),
              if (current) ...[
                const SizedBox(width: AppSpacing.sm),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(dimension: 8),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// VERSIONS and PHOTOS under the plates: side by side when the editor is
/// wide enough for both, else one under the other.
class _Extras extends StatelessWidget {
  const _Extras({required this.children});

  final List<Widget> children;

  /// Room for two plates side by side.
  static const _pairWidth = 720.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (children.length < 2 || constraints.maxWidth < _pairWidth) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: children,
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [for (final child in children) Expanded(child: child)],
      );
    },
  );
}
