import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hotkey_manager/hotkey_manager.dart';

import '../../models/fluid_background_state.dart';
import '../../services/artist_names.dart';
import '../../services/playback_picker_memory.dart';
import '../../services/desktop_lyric_presentation.dart';

enum LibraryViewMode { list, indexed }

enum PlaylistViewMode { cards, split }

enum GroupViewMode { list, indexedGrid }

enum GroupCollectionSortMode { name, songCount, playCount }

enum KaraokeLyricsMode { timedOnly, all }

/// The three playback-page lyric trajectories. Karaoke glyph motion is separate.
enum LyricScrollEffect { standard, dynamic, elastic }

LyricScrollEffect decodeLyricScrollEffect(
  String? value, {
  bool legacyElastic = false,
}) => LyricScrollEffect.values.firstWhere(
  (effect) => effect.name == value,
  orElse: () =>
      legacyElastic ? LyricScrollEffect.elastic : LyricScrollEffect.standard,
);

KaraokeLyricsMode decodeKaraokeLyricsMode(String? value) =>
    KaraokeLyricsMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => KaraokeLyricsMode.timedOnly,
    );

PlaybackArtworkBackgroundStyle decodePlaybackArtworkBackgroundStyle(
  String? value,
) => PlaybackArtworkBackgroundStyle.values.firstWhere(
  (style) => style.name == value,
  orElse: () => PlaybackArtworkBackgroundStyle.fluid,
);

FluidBackgroundQuality decodeFluidBackgroundQuality(String? value) =>
    FluidBackgroundQuality.values.firstWhere(
      (quality) => quality.name == value,
      orElse: () => FluidBackgroundQuality.automatic,
    );

GroupViewMode _decodeGroupViewMode(
  String? storedValue, {
  required bool legacyGrid,
}) {
  // The former two-column card grid was removed. Migrate both its persisted
  // name and the older boolean preference to the compact indexed view.
  if (storedValue == 'grid') return GroupViewMode.indexedGrid;
  for (final mode in GroupViewMode.values) {
    if (mode.name == storedValue) return mode;
  }
  return legacyGrid ? GroupViewMode.indexedGrid : GroupViewMode.list;
}

class SettingsProvider with ChangeNotifier {
  PlaybackPickerMemory _playbackPickerMemory = const PlaybackPickerMemory();
  PlaybackPickerMemory get playbackPickerMemory => _playbackPickerMemory;
  Future<void> rememberPlaybackPicker(PlaybackPickerMemory memory) async {
    _playbackPickerMemory = memory;
    final payload = jsonEncode(memory.toJson());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('playback_picker_memory_403', payload);
  }

  static const double defaultLyricFontSize = 20.0;
  static const double minLyricFontSize = 12.0;
  static const double maxLyricFontSize = 40.0;
  static const double maxPlaybackLyricFontSize = 60.0;
  static double maxLyricFontSizeFor(Size viewport) => maxPlaybackLyricFontSize;
  double lyricFontSizeFor(Size viewport) => normalizedLyricFontSize(
    _fontSize,
    maximum: maxLyricFontSizeFor(viewport),
  );
  static double normalizedLyricFontSize(
    double size, {
    double maximum = maxPlaybackLyricFontSize,
  }) => size.isFinite
      ? size.clamp(minLyricFontSize, maximum).roundToDouble()
      : defaultLyricFontSize;
  static const _enableGlobalHotkeysKey = 'enableGlobalHotkeys';
  static const _playPauseHotKeyKey = 'playPauseHotKey';
  static const _nextTrackHotKeyKey = 'nextTrackHotKey';
  static const _prevTrackHotKeyKey = 'prevTrackHotKey';
  static const _volumeUpHotKeyKey = 'volumeUpHotKey';
  static const _volumeDownHotKeyKey = 'volumeDownHotKey';

  static const _prefsKey = 'maxLinesPerLyric';
  static const _fontSizeKey = 'fontSize';
  static const _lyricAlignmentKey = 'lyricAlignment';
  static const _useBlurBackgroundKey = 'useBlurBackground'; // 模糊背景设置的 key
  static const _useDynamicColorKey = 'useDynamicColor'; // 动态颜色设置的 key
  static const _disableHomeThemeColorKey = 'disableHomeThemeColor';
  static const _allowAnyFormatKey = 'allowAnyFormat'; // 允许任何格式设置的 key
  static const _forceSingleLineLyricKey =
      'forceSingleLineLyric'; // 强制单行歌词设置的 key
  static const _showAlbumNameKey = 'showAlbumName'; // 显示专辑名称设置的 key

  static const _enableOnlineLyricsKey = 'enableOnlineLyrics';
  static const _enableLyricTranslationKey = 'enableLyricTranslation';
  static const _enableLyricSourceFallbackKey = 'enableLyricSourceFallback';
  static const _enableTimedLyricSourceFallbackKey =
      'enableTimedLyricSourceFallback';
  static const _lyricVerticalSpacingKey =
      'lyricVerticalSpacing'; // 歌词垂直间距设置的 key
  static const _primaryLyricSourceKey = 'primaryLyricSource'; // 主要歌词源设置的 key
  static const _secondaryLyricSourceKey =
      'secondaryLyricSource'; // 备用歌词源设置的 key
  static const _addLyricPaddingKey = 'addLyricPadding'; // 歌词上下补位设置的 key
  static const _artistSeparatorsKey = 'artistSeparators'; // 艺术家分隔符设置的 key
  static const _artistSlashDefaultsMigratedKey =
      'artistSlashDefaultsMigrated400';
  static const _minimizeToTrayKey = 'minimizeToTray'; // 最小化到托盘设置的 key
  static const _enableLyricBlurKey = 'enableLyricBlur'; // 歌词模糊效果设置的 key
  static const _enableLyricElasticScrollKey = 'enableLyricElasticScroll';
  static const _lyricScrollEffectKey = 'lyricScrollEffect';
  static const _enableKaraokeLyricsKey = 'enableKaraokeLyrics';
  static const _playbackImmersiveEnabledKey = 'playbackImmersiveEnabled';
  static const _playbackCoverScaleKey = 'playbackCoverScale';
  static const _karaokeLyricsModeKey = 'karaokeLyricsMode';
  static const _sleepTimerFinishCurrentTrackKey =
      'sleepTimerFinishCurrentTrack';
  static const _highlightActiveLyricKey = 'highlightActiveLyric';
  static const _activeLyricHighlightColorKey = 'activeLyricHighlightColor';
  static const _lyricFontWeightKey = 'lyricFontWeight';
  static const _playbackLyricGlowEnabledKey = 'playbackLyricGlowEnabled';
  static const _playbackLyricGlowRadiusKey = 'playbackLyricGlowRadius';
  static const _showTaskbarProgressKey =
      'showTaskbarProgress'; // 任务栏进度显示设置的 key
  static const _hiddenPagesKey = 'hiddenPages'; // 隐藏页面设置的 key
  static const _enableDynamicBackgroundKey =
      'enableDynamicBackground'; // 动态背景设置的 key
  static const _audioDeviceNameKey = 'audio_device_name';
  static const _audioDeviceDescKey = 'audio_device_desc';
  static const _audioDeviceIsAutoKey = 'audio_device_is_auto';
  static const _ignorePlaybackErrorsKey = 'ignorePlaybackErrors';
  static const _pauseOnAudioInterruptionKey = 'pauseOnAudioInterruption';
  static const _preferExternalLyricsKey = 'preferExternalLyrics';
  static const _autoAdjustLyricLayoutKey =
      'autoAdjustLyricLayout'; // 自动调节歌词字体与间距设置的 key

  static const _enableLoudnessKey = 'enableLoudness';
  static const _enableReplayGainKey = 'enableReplayGain';
  static const _enableGaplessPlaybackKey = 'enableGaplessPlayback';
  static const _showAudioAnalysisKey = 'showAudioAnalysis';
  static const _homeThemeImagePathKey = 'homeThemeImagePath';
  static const _playbackThemeImagePathKey = 'playbackThemeImagePath';
  static const _homeThemeImageEnabledKey = 'homeThemeImageEnabled';
  static const _playbackThemeImageEnabledKey = 'playbackThemeImageEnabled';
  static const _homeThemeImageDimKey = 'homeThemeImageDim';
  static const _playbackThemeImageDimKey = 'playbackThemeImageDim';
  static const _homeThemeImageBlurKey = 'homeThemeImageBlur';
  static const _playbackThemeImageBlurKey = 'playbackThemeImageBlur';
  static const _homeAlbumArtBackgroundDimKey = 'homeAlbumArtBackgroundDim';
  static const _playbackAlbumArtBackgroundDimKey =
      'playbackAlbumArtBackgroundDim';
  static const _homeAlbumArtBackgroundBlurKey = 'homeAlbumArtBackgroundBlur';
  static const _playbackAlbumArtBackgroundBlurKey =
      'playbackAlbumArtBackgroundBlur';
  static const _followAlbumArtOnHomeKey = 'followAlbumArtOnHome';
  static const _followAlbumArtOnPlaybackKey = 'followAlbumArtOnPlayback';
  static const _playbackArtworkBackgroundStyleKey =
      'playbackArtworkBackgroundStyle';
  static const _fluidBackgroundQualityKey = 'fluidBackgroundQuality';
  static const _libraryViewModeKey = 'libraryViewMode';
  static const _playlistViewModeKey = 'playlistViewMode';
  static const _artistGroupGridViewKey = 'artistGroupGridView';
  static const _albumGroupGridViewKey = 'albumGroupGridView';
  static const _artistGroupViewModeKey = 'artistGroupViewMode';
  static const _albumGroupViewModeKey = 'albumGroupViewMode';
  static const _artistGroupSortModeKey = 'artistGroupSortMode';
  static const _albumGroupSortModeKey = 'albumGroupSortMode';
  static const _artistGroupSortDescendingKey = 'artistGroupSortDescending';
  static const _albumGroupSortDescendingKey = 'albumGroupSortDescending';
  static const _artistGroupCoverPathsKey = 'artistGroupCoverPaths';
  static const _albumGroupCoverPathsKey = 'albumGroupCoverPaths';
  static const _desktopLyricsEnabledKey = 'desktopLyricsEnabled';
  static const _desktopLyricsLockedKey = 'desktopLyricsLocked';
  static const _desktopLyricsColorKey = 'desktopLyricsColor';
  static const _desktopLyricsCustomColorsKey = 'desktopLyricsCustomColors';
  static const _desktopLyricsFontSizeKey = 'desktopLyricsFontSize';
  static const _desktopLyricsOpacityKey = 'desktopLyricsOpacity';
  static const _desktopLyricsFontWeightKey = 'desktopLyricsFontWeight';
  static const _desktopLyricsOutlineEnabledKey = 'desktopLyricsOutlineEnabled';
  static const _desktopLyricsOutlineWidthKey = 'desktopLyricsOutlineWidth';
  static const _desktopLyricsOutlineColorKey = 'desktopLyricsOutlineColor';
  static const _desktopLyricsOutlineOpacityKey = 'desktopLyricsOutlineOpacity';
  static const _desktopLyricsAutoSizeKey = 'desktopLyricsAutoSize';
  static const _desktopLyricsMaxLinesKey = 'desktopLyricsMaxLines';
  static const _desktopLyricsMinFontSizeKey = 'desktopLyricsMinFontSize';
  static const _desktopLyricsTransitionKey = 'desktopLyricsTransition';
  static const _desktopLyricsKaraokeKey = 'desktopLyricsKaraoke';
  static const _desktopLyricsHighlightColorKey = 'desktopLyricsHighlightColor';
  static const _desktopLyricsAlignmentKey = 'desktopLyricsAlignment';

  int _maxLinesPerLyric = 2;
  double _fontSize = defaultLyricFontSize;
  TextAlign _lyricAlignment = TextAlign.left; // 默认左侧对齐
  bool _useBlurBackground = true; // 默认启用模糊背景
  bool _useDynamicColor = true; // 默认启用动态颜色
  bool _disableHomeThemeColor = false;
  bool _allowAnyFormat = false; // 默认不允许任何格式
  bool _forceSingleLineLyric = false; // 默认不强制单行显示歌词
  double _lyricVerticalSpacing = 6.0; // 默认歌词垂直间距为6.0
  bool _addLyricPadding = true; // 默认启用歌词上下补位
  bool _minimizeToTray = false; // 默认不启用最小化到托盘
  bool _enableLyricBlur = false;
  LyricScrollEffect _lyricScrollEffect = LyricScrollEffect.standard;
  bool _enableKaraokeLyrics = false;
  bool _smoothKaraokeMotion = false;
  bool _playbackImmersiveEnabled = false;
  double _playbackCoverScale = 1;
  KaraokeLyricsMode _karaokeLyricsMode = KaraokeLyricsMode.timedOnly;
  bool _sleepTimerFinishCurrentTrack = false;
  bool _highlightActiveLyric = true;
  int _activeLyricHighlightColor = 0xFFFFFFFF;
  int _lyricFontWeightIndex = 7; // W800，FontWeight.values 使用零基索引
  bool _playbackLyricGlowEnabled = false;
  double _playbackLyricGlowRadius = 8.0;
  bool _showAlbumName = false; // 默认不显示专辑名称
  bool _enableDynamicBackground = false; // 默认不启用动态背景
  bool _audioDeviceIsAuto = true; // 默认音频设备为自动
  String? _audioDeviceName; // 音频设备名称
  String? _audioDeviceDesc; // 音频设备描述
  bool _ignorePlaybackErrors = false; // 默认不忽略播放错误
  bool _pauseOnAudioInterruption = true; // 默认在其他应用占用音频焦点时暂停
  bool _preferExternalLyrics = true; // 默认优先读取同名外置LRC歌词
  bool _autoAdjustLyricLayout = false; // 默认不自动调节歌词布局
  bool _enableLoudness = false;
  bool _enableReplayGain = false;
  bool _enableGaplessPlayback = false; // 默认不启用无缝播放
  bool _showAudioAnalysis = false; // 默认保持播放页底栏简洁

  String? _homeThemeImagePath;
  String? _playbackThemeImagePath;
  bool _homeThemeImageEnabled = false;
  bool _playbackThemeImageEnabled = false;
  double _homeThemeImageDim = 0.2;
  double _playbackThemeImageDim = 0.2;
  double _homeThemeImageBlur = 0.0;
  double _playbackThemeImageBlur = 0.0;
  double _homeAlbumArtBackgroundDim = 0.3;
  double _playbackAlbumArtBackgroundDim = 0.3;
  double _homeAlbumArtBackgroundBlur = 40.0;
  double _playbackAlbumArtBackgroundBlur = 40.0;
  bool _followAlbumArtOnHome = false;
  bool _followAlbumArtOnPlayback = true;
  PlaybackArtworkBackgroundStyle _playbackArtworkBackgroundStyle =
      PlaybackArtworkBackgroundStyle.fluid;
  FluidBackgroundQuality _fluidBackgroundQuality =
      FluidBackgroundQuality.automatic;
  LibraryViewMode _libraryViewMode = LibraryViewMode.list;
  PlaylistViewMode _playlistViewMode = PlaylistViewMode.cards;
  GroupViewMode _artistGroupViewMode = GroupViewMode.list;
  GroupViewMode _albumGroupViewMode = GroupViewMode.list;
  GroupCollectionSortMode _artistGroupSortMode = GroupCollectionSortMode.name;
  GroupCollectionSortMode _albumGroupSortMode = GroupCollectionSortMode.name;
  bool _artistGroupSortDescending = false;
  bool _albumGroupSortDescending = false;
  Map<String, String> _artistGroupCoverPaths = {};
  Map<String, String> _albumGroupCoverPaths = {};
  bool _desktopLyricsEnabled = false;
  bool _desktopLyricsLocked = false;
  int _desktopLyricsColor = 0xFF00A9D6;
  List<int> _desktopLyricsCustomColors = <int>[];
  double _desktopLyricsFontSize = 22.0;
  double _desktopLyricsOpacity = 1.0;
  int _desktopLyricsFontWeight = 600;
  bool _desktopLyricsOutlineEnabled = false;
  double _desktopLyricsOutlineWidth = 1.15;
  int _desktopLyricsOutlineColor = 0xFFFFFFFF;
  double _desktopLyricsOutlineOpacity = 1.0;
  bool _desktopLyricsAutoSize = false;
  int _desktopLyricsMaxLines = 3;
  double _desktopLyricsMinFontSize = 12;
  bool _desktopLyricsTransition = true;
  bool _desktopLyricsKaraoke = false;
  int? _desktopLyricsHighlightColor;
  TextAlign _desktopLyricsAlignment = TextAlign.center;

  bool _enableGlobalHotkeys = true;
  HotKey? _playPauseHotKey;
  HotKey? _nextTrackHotKey;
  HotKey? _prevTrackHotKey;
  HotKey? _volumeUpHotKey;
  HotKey? _volumeDownHotKey;

  bool _showTaskbarProgress = false;
  bool _enableOnlineLyrics = false; // 默认不启用从网络获取歌词
  bool _autoUpdateDownload = true;
  bool get autoUpdateDownload => _autoUpdateDownload;

  Future<void> setAutoUpdateDownload(bool value) async {
    await initializationFuture;
    if (_autoUpdateDownload == value) return;
    _autoUpdateDownload = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('autoUpdateDownload419', value);
  }

  bool _enableLyricTranslation = false; // 默认不显示网络歌词翻译
  bool _enableLyricSourceFallback = false; // 默认仅使用用户选择的歌词源
  bool _enableTimedLyricSourceFallback = false;
  String _primaryLyricSource = 'netease'; // 默认主要歌词源为网易云音乐
  String _secondaryLyricSource = 'qq'; // 与网易优先的回退顺序一致；回退默认关闭

  // 隐藏页面列表，默认为空（都不隐藏）
  List<String> _hiddenPages = [];

  // 默认艺术家分隔符
  List<String> _artistSeparators = List.of(defaultArtistSeparators);

  int get maxLinesPerLyric => _maxLinesPerLyric;
  double get fontSize => _fontSize;
  TextAlign get lyricAlignment => _lyricAlignment;
  bool get useBlurBackground => _useBlurBackground; // 获取模糊背景设置
  bool get useDynamicColor => _useDynamicColor; // 获取动态颜色设置
  bool get disableHomeThemeColor => _disableHomeThemeColor;
  bool get allowAnyFormat => _allowAnyFormat; // 获取允许任何格式设置
  bool get forceSingleLineLyric => _forceSingleLineLyric; // 获取强制单行歌词设置
  double get lyricVerticalSpacing => _lyricVerticalSpacing; // 获取歌词垂直间距
  bool get addLyricPadding => _addLyricPadding; // 获取歌词上下补位设置
  bool get minimizeToTray => _minimizeToTray; // 获取最小化到托盘设置
  bool get enableLyricBlur => _enableLyricBlur; // 获取歌词模糊效果设置
  bool get highlightActiveLyric => _highlightActiveLyric;
  int get activeLyricHighlightColor => _activeLyricHighlightColor;
  double get lyricBlurStrength => 4.0;
  int get lyricFontWeightIndex => _lyricFontWeightIndex;
  FontWeight get lyricFontWeight => FontWeight.values[_lyricFontWeightIndex];
  bool get playbackLyricGlowEnabled => _playbackLyricGlowEnabled;
  double get playbackLyricGlowRadius => _playbackLyricGlowRadius;
  bool get showTaskbarProgress => _showTaskbarProgress; // 获取任务栏进度显示设置
  bool get showAlbumName => _showAlbumName; // 获取显示专辑名称设置
  bool get enableDynamicBackground => _enableDynamicBackground; // 获取动态背景设置

  bool get enableOnlineLyrics => _enableOnlineLyrics;
  bool get enableLyricTranslation => _enableLyricTranslation;
  bool get enableLyricSourceFallback => _enableLyricSourceFallback;
  bool get enableTimedLyricSourceFallback => _enableTimedLyricSourceFallback;
  String get primaryLyricSource => _primaryLyricSource; // 获取主要歌词源
  String get secondaryLyricSource => _secondaryLyricSource; // 获取备用歌词源

  List<String> get hiddenPages => _hiddenPages; // 获取隐藏页面列表

  List<String> get artistSeparators => _artistSeparators; // 获取艺术家分隔符

  bool get audioDeviceIsAuto => _audioDeviceIsAuto;
  String? get audioDeviceName => _audioDeviceName;
  String? get audioDeviceDesc => _audioDeviceDesc;
  bool get ignorePlaybackErrors => _ignorePlaybackErrors;
  bool get pauseOnAudioInterruption => _pauseOnAudioInterruption;

  bool get preferExternalLyrics => _preferExternalLyrics; // 获取优先读取外置LRC歌词设置
  bool get autoAdjustLyricLayout => _autoAdjustLyricLayout; // 获取是否自动调节歌词布局
  LyricScrollEffect get lyricScrollEffect => _lyricScrollEffect;
  // Other lyric surfaces still consume the former boolean preference.
  bool get enableLyricElasticScroll =>
      _lyricScrollEffect == LyricScrollEffect.elastic;
  bool get enableKaraokeLyrics => _enableKaraokeLyrics;
  bool get smoothKaraokeMotion => _smoothKaraokeMotion;
  bool get playbackImmersiveEnabled => _playbackImmersiveEnabled;
  double get playbackCoverScale => _playbackCoverScale;
  KaraokeLyricsMode get karaokeLyricsMode => _karaokeLyricsMode;
  bool get sleepTimerFinishCurrentTrack => _sleepTimerFinishCurrentTrack;
  bool get enableLoudness => _enableLoudness;
  bool get enableReplayGain => _enableReplayGain;
  bool get enableGaplessPlayback => _enableGaplessPlayback;
  bool get showAudioAnalysis => _showAudioAnalysis;
  String? get homeThemeImagePath => _homeThemeImagePath;
  String? get playbackThemeImagePath => _playbackThemeImagePath;
  bool get homeThemeImageEnabled => _homeThemeImageEnabled;
  bool get playbackThemeImageEnabled => _playbackThemeImageEnabled;
  double get homeThemeImageDim => _homeThemeImageDim;
  double get playbackThemeImageDim => _playbackThemeImageDim;
  double get homeThemeImageBlur => _homeThemeImageBlur;
  double get playbackThemeImageBlur => _playbackThemeImageBlur;
  double get homeAlbumArtBackgroundDim => _homeAlbumArtBackgroundDim;
  double get playbackAlbumArtBackgroundDim => _playbackAlbumArtBackgroundDim;
  double get homeAlbumArtBackgroundBlur => _homeAlbumArtBackgroundBlur;
  double get playbackAlbumArtBackgroundBlur => _playbackAlbumArtBackgroundBlur;
  bool get followAlbumArtOnHome => _followAlbumArtOnHome;
  bool get followAlbumArtOnPlayback => _followAlbumArtOnPlayback;
  PlaybackArtworkBackgroundStyle get playbackArtworkBackgroundStyle =>
      _playbackArtworkBackgroundStyle;
  FluidBackgroundQuality get fluidBackgroundQuality => _fluidBackgroundQuality;
  LibraryViewMode get libraryViewMode => _libraryViewMode;
  PlaylistViewMode get playlistViewMode => _playlistViewMode;
  GroupViewMode get artistGroupViewMode => _artistGroupViewMode;
  GroupViewMode get albumGroupViewMode => _albumGroupViewMode;
  GroupCollectionSortMode get artistGroupSortMode => _artistGroupSortMode;
  GroupCollectionSortMode get albumGroupSortMode => _albumGroupSortMode;
  bool get artistGroupSortDescending => _artistGroupSortDescending;
  bool get albumGroupSortDescending => _albumGroupSortDescending;
  bool get artistGroupGridView => _artistGroupViewMode != GroupViewMode.list;
  bool get albumGroupGridView => _albumGroupViewMode != GroupViewMode.list;
  Map<String, String> get artistGroupCoverPaths =>
      Map.unmodifiable(_artistGroupCoverPaths);
  Map<String, String> get albumGroupCoverPaths =>
      Map.unmodifiable(_albumGroupCoverPaths);
  bool get desktopLyricsEnabled => _desktopLyricsEnabled;
  bool get desktopLyricsLocked => _desktopLyricsLocked;
  int get desktopLyricsColor => _desktopLyricsColor;
  List<int> get desktopLyricsCustomColors =>
      List<int>.unmodifiable(_desktopLyricsCustomColors);
  double get desktopLyricsFontSize => _desktopLyricsFontSize;
  double get desktopLyricsOpacity => _desktopLyricsOpacity;
  int get desktopLyricsFontWeight => _desktopLyricsFontWeight;
  bool get desktopLyricsOutlineEnabled => _desktopLyricsOutlineEnabled;
  double get desktopLyricsOutlineWidth => _desktopLyricsOutlineWidth;
  int get desktopLyricsOutlineColor => _desktopLyricsOutlineColor;
  double get desktopLyricsOutlineOpacity => _desktopLyricsOutlineOpacity;
  bool get desktopLyricsAutoSize => _desktopLyricsAutoSize;
  int get desktopLyricsMaxLines => _desktopLyricsMaxLines;
  double get desktopLyricsMinFontSize => _desktopLyricsMinFontSize;
  bool get desktopLyricsTransition => _desktopLyricsTransition;
  bool get desktopLyricsKaraoke => _desktopLyricsKaraoke;
  TextAlign get desktopLyricsAlignment => _desktopLyricsAlignment;
  int get desktopLyricsHighlightColor =>
      _desktopLyricsHighlightColor ??
      desktopLyricHighlightColor(
        _desktopLyricsColor,
        _desktopLyricsOutlineColor,
      );

  bool get enableGlobalHotkeys => _enableGlobalHotkeys;
  HotKey? get playPauseHotKey => _playPauseHotKey;
  HotKey? get nextTrackHotKey => _nextTrackHotKey;
  HotKey? get prevTrackHotKey => _prevTrackHotKey;
  HotKey? get volumeUpHotKey => _volumeUpHotKey;
  HotKey? get volumeDownHotKey => _volumeDownHotKey;

  late final Future<void> initializationFuture;

  SettingsProvider() {
    initializationFuture = _loadFromPrefs();
  }

  T? _readPreference<T>(SharedPreferences prefs, String key) {
    final value = prefs.get(key);
    if (value == null) return null;
    if (value is T) return value as T;
    debugPrint('忽略类型不兼容的设置项 $key：期望 $T，实际 ${value.runtimeType}');
    return null;
  }

  double? _readDoublePreference(SharedPreferences prefs, String key) {
    final value = prefs.get(key);
    if (value == null) return null;
    if (value is num) return value.toDouble();
    debugPrint('忽略类型不兼容的数值设置项 $key：实际 ${value.runtimeType}');
    return null;
  }

  Future<void> _loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _autoUpdateDownload =
        _readPreference<bool>(prefs, 'autoUpdateDownload419') ?? true;
    try {
      final saved = jsonDecode(
        _readPreference<String>(prefs, 'playback_picker_memory_403') ?? '{}',
      );
      if (saved is Map<String, dynamic>) {
        _playbackPickerMemory = PlaybackPickerMemory.fromJson(saved);
      }
    } on FormatException {
      _playbackPickerMemory = const PlaybackPickerMemory();
    }
    _maxLinesPerLyric = _readPreference<int>(prefs, _prefsKey) ?? 2;
    _fontSize = normalizedLyricFontSize(
      _readDoublePreference(prefs, _fontSizeKey) ?? defaultLyricFontSize,
      maximum: maxPlaybackLyricFontSize,
    );
    _useBlurBackground =
        _readPreference<bool>(prefs, _useBlurBackgroundKey) ?? true;
    _useDynamicColor =
        _readPreference<bool>(prefs, _useDynamicColorKey) ?? true; // 加载动态颜色设置
    _disableHomeThemeColor =
        _readPreference<bool>(prefs, _disableHomeThemeColorKey) ?? false;
    _allowAnyFormat =
        _readPreference<bool>(prefs, _allowAnyFormatKey) ?? false; // 加载允许任何格式设置
    _forceSingleLineLyric =
        _readPreference<bool>(prefs, _forceSingleLineLyricKey) ??
        false; // 加载强制单行歌词设置
    _showAlbumName =
        _readPreference<bool>(prefs, _showAlbumNameKey) ?? false; // 加载显示专辑名称设置
    _enableOnlineLyrics =
        _readPreference<bool>(prefs, _enableOnlineLyricsKey) ?? false;
    _enableLyricTranslation =
        _readPreference<bool>(prefs, _enableLyricTranslationKey) ?? false;
    _enableLyricSourceFallback =
        _readPreference<bool>(prefs, _enableLyricSourceFallbackKey) ?? false;
    _enableTimedLyricSourceFallback =
        _readPreference<bool>(prefs, _enableTimedLyricSourceFallbackKey) ??
        false;
    _lyricVerticalSpacing =
        _readDoublePreference(prefs, _lyricVerticalSpacingKey) ??
        6.0; // 加载歌词垂直间距设置
    _addLyricPadding =
        _readPreference<bool>(prefs, _addLyricPaddingKey) ?? true; // 加载歌词上下补位设置
    _minimizeToTray =
        _readPreference<bool>(prefs, _minimizeToTrayKey) ?? false; // 加载最小化到托盘设置
    _enableLyricBlur =
        _readPreference<bool>(prefs, _enableLyricBlurKey) ?? false;
    _lyricScrollEffect = decodeLyricScrollEffect(
      _readPreference<String>(prefs, _lyricScrollEffectKey),
      legacyElastic:
          _readPreference<bool>(prefs, _enableLyricElasticScrollKey) ?? false,
    );
    _enableKaraokeLyrics =
        _readPreference<bool>(prefs, _enableKaraokeLyricsKey) ?? false;
    _smoothKaraokeMotion =
        _readPreference<bool>(prefs, 'smoothKaraokeMotion414') ?? false;
    _karaokeLyricsMode = decodeKaraokeLyricsMode(
      _readPreference<String>(prefs, _karaokeLyricsModeKey),
    );
    _sleepTimerFinishCurrentTrack =
        _readPreference<bool>(prefs, _sleepTimerFinishCurrentTrackKey) ?? false;
    _highlightActiveLyric =
        _readPreference<bool>(prefs, _highlightActiveLyricKey) ?? true;
    _activeLyricHighlightColor =
        _readPreference<int>(prefs, _activeLyricHighlightColorKey) ??
        0xFFFFFFFF;
    _lyricFontWeightIndex =
        (_readPreference<int>(prefs, _lyricFontWeightKey) ?? 7)
            .clamp(0, 8)
            .toInt();
    await prefs.remove('duetLyricLayout');
    await prefs.remove('lyricBlurStrength');
    _playbackLyricGlowEnabled =
        _readPreference<bool>(prefs, _playbackLyricGlowEnabledKey) ?? false;
    _playbackLyricGlowRadius =
        (_readDoublePreference(prefs, _playbackLyricGlowRadiusKey) ?? 8.0)
            .clamp(2.0, 20.0);
    // The playback page now always opens on artwork. Remove the retired
    // preference so older installations cannot restore the lyrics-first mode.
    await prefs.remove('playbackInitialView');
    _playbackImmersiveEnabled =
        _readPreference<bool>(prefs, _playbackImmersiveEnabledKey) ?? false;
    final coverScale = _readDoublePreference(prefs, _playbackCoverScaleKey);
    _playbackCoverScale = coverScale == .9 || coverScale == .8
        ? coverScale!
        : coverScale == .6
        ? .8
        : 1;
    if (coverScale == .6) {
      await prefs.setDouble(_playbackCoverScaleKey, .8);
    }
    _primaryLyricSource =
        _readPreference<String>(prefs, _primaryLyricSourceKey) ??
        'netease'; // 加载主要歌词源设置
    _secondaryLyricSource =
        _readPreference<String>(prefs, _secondaryLyricSourceKey) ??
        'qq'; // 加载备用歌词源设置
    _showTaskbarProgress =
        _readPreference<bool>(prefs, _showTaskbarProgressKey) ??
        false; // 加载任务栏进度显示设置
    _enableDynamicBackground = false;

    _audioDeviceIsAuto =
        _readPreference<bool>(prefs, _audioDeviceIsAutoKey) ?? true;
    _audioDeviceName = _readPreference<String>(prefs, _audioDeviceNameKey);
    _audioDeviceDesc = _readPreference<String>(prefs, _audioDeviceDescKey);
    _ignorePlaybackErrors =
        _readPreference<bool>(prefs, _ignorePlaybackErrorsKey) ?? false;
    _pauseOnAudioInterruption =
        _readPreference<bool>(prefs, _pauseOnAudioInterruptionKey) ?? true;
    _preferExternalLyrics =
        _readPreference<bool>(prefs, _preferExternalLyricsKey) ?? true;
    _autoAdjustLyricLayout = false;
    await prefs.remove(_enableDynamicBackgroundKey);
    await prefs.remove(_autoAdjustLyricLayoutKey);
    _enableLoudness = _readPreference<bool>(prefs, _enableLoudnessKey) ?? false;
    _enableReplayGain =
        _readPreference<bool>(prefs, _enableReplayGainKey) ?? false;
    _enableGaplessPlayback =
        _readPreference<bool>(prefs, _enableGaplessPlaybackKey) ?? false;
    _showAudioAnalysis =
        _readPreference<bool>(prefs, _showAudioAnalysisKey) ?? false;
    _homeThemeImagePath = _readPreference<String>(
      prefs,
      _homeThemeImagePathKey,
    );
    _playbackThemeImagePath = _readPreference<String>(
      prefs,
      _playbackThemeImagePathKey,
    );
    _homeThemeImageEnabled =
        _readPreference<bool>(prefs, _homeThemeImageEnabledKey) ?? false;
    _playbackThemeImageEnabled =
        _readPreference<bool>(prefs, _playbackThemeImageEnabledKey) ?? false;
    if (_playbackThemeImageEnabled) {
      final path = _playbackThemeImagePath;
      _playbackThemeImageEnabled =
          path != null && path.isNotEmpty && await File(path).exists();
      if (!_playbackThemeImageEnabled) {
        await prefs.setBool(_playbackThemeImageEnabledKey, false);
      }
    }
    final removedNotificationThemePath = _readPreference<String>(
      prefs,
      'notificationThemeImagePath',
    );
    if (removedNotificationThemePath != null &&
        removedNotificationThemePath.isNotEmpty) {
      try {
        final removedFile = File(removedNotificationThemePath);
        if (await removedFile.exists()) await removedFile.delete();
      } catch (_) {
        // The removed feature must not block settings initialization.
      }
    }
    await prefs.remove('notificationThemeImagePath');
    await prefs.remove('notificationThemeImageEnabled');
    _homeThemeImageDim =
        (_readDoublePreference(prefs, _homeThemeImageDimKey) ?? 0.2).clamp(
          0.2,
          0.9,
        );
    _playbackThemeImageDim =
        (_readDoublePreference(prefs, _playbackThemeImageDimKey) ?? 0.2).clamp(
          0.2,
          0.9,
        );
    _homeThemeImageBlur =
        (_readDoublePreference(prefs, _homeThemeImageBlurKey) ?? 0.0).clamp(
          0.0,
          40.0,
        );
    _playbackThemeImageBlur =
        (_readDoublePreference(prefs, _playbackThemeImageBlurKey) ?? 0.0).clamp(
          0.0,
          40.0,
        );
    _homeAlbumArtBackgroundDim =
        (_readDoublePreference(prefs, _homeAlbumArtBackgroundDimKey) ?? 0.3)
            .clamp(0.2, 0.9);
    _playbackAlbumArtBackgroundDim =
        (_readDoublePreference(prefs, _playbackAlbumArtBackgroundDimKey) ?? 0.3)
            .clamp(0.2, 0.9);
    _homeAlbumArtBackgroundBlur =
        (_readDoublePreference(prefs, _homeAlbumArtBackgroundBlurKey) ?? 40.0)
            .clamp(0.0, 40.0);
    _playbackAlbumArtBackgroundBlur =
        (_readDoublePreference(prefs, _playbackAlbumArtBackgroundBlurKey) ??
                40.0)
            .clamp(0.0, 40.0);
    _followAlbumArtOnHome =
        _readPreference<bool>(prefs, _followAlbumArtOnHomeKey) ?? false;
    _followAlbumArtOnPlayback =
        _readPreference<bool>(prefs, _followAlbumArtOnPlaybackKey) ?? true;
    _playbackArtworkBackgroundStyle = decodePlaybackArtworkBackgroundStyle(
      _readPreference<String>(prefs, _playbackArtworkBackgroundStyleKey),
    );
    _fluidBackgroundQuality = decodeFluidBackgroundQuality(
      _readPreference<String>(prefs, _fluidBackgroundQualityKey),
    );
    _libraryViewMode =
        _readPreference<String>(prefs, _libraryViewModeKey) ==
            LibraryViewMode.indexed.name
        ? LibraryViewMode.indexed
        : LibraryViewMode.list;
    _playlistViewMode =
        _readPreference<String>(prefs, _playlistViewModeKey) ==
            PlaylistViewMode.split.name
        ? PlaylistViewMode.split
        : PlaylistViewMode.cards;
    _artistGroupViewMode = _decodeGroupViewMode(
      _readPreference<String>(prefs, _artistGroupViewModeKey),
      legacyGrid:
          _readPreference<bool>(prefs, _artistGroupGridViewKey) ?? false,
    );
    _albumGroupViewMode = _decodeGroupViewMode(
      _readPreference<String>(prefs, _albumGroupViewModeKey),
      legacyGrid: _readPreference<bool>(prefs, _albumGroupGridViewKey) ?? false,
    );
    _artistGroupSortMode = GroupCollectionSortMode.values.firstWhere(
      (mode) =>
          mode.name == _readPreference<String>(prefs, _artistGroupSortModeKey),
      orElse: () => GroupCollectionSortMode.name,
    );
    _albumGroupSortMode = GroupCollectionSortMode.values.firstWhere(
      (mode) =>
          mode.name == _readPreference<String>(prefs, _albumGroupSortModeKey),
      orElse: () => GroupCollectionSortMode.name,
    );
    _artistGroupSortDescending =
        _readPreference<bool>(prefs, _artistGroupSortDescendingKey) ?? false;
    _albumGroupSortDescending =
        _readPreference<bool>(prefs, _albumGroupSortDescendingKey) ?? false;
    _artistGroupCoverPaths = _decodeStringMap(
      _readPreference<String>(prefs, _artistGroupCoverPathsKey),
    );
    _albumGroupCoverPaths = _decodeStringMap(
      _readPreference<String>(prefs, _albumGroupCoverPathsKey),
    );
    _desktopLyricsEnabled =
        _readPreference<bool>(prefs, _desktopLyricsEnabledKey) ?? false;
    _desktopLyricsLocked =
        _readPreference<bool>(prefs, _desktopLyricsLockedKey) ?? false;
    _desktopLyricsColor =
        _readPreference<int>(prefs, _desktopLyricsColorKey) ?? 0xFF00A9D6;
    _desktopLyricsCustomColors =
        (_readPreference<List<String>>(prefs, _desktopLyricsCustomColorsKey) ??
                const <String>[])
            .map((value) => int.tryParse(value, radix: 16))
            .whereType<int>()
            .take(5)
            .toList(growable: true);
    final desktopSize =
        _readDoublePreference(prefs, _desktopLyricsFontSizeKey) ?? 22.0;
    _desktopLyricsFontSize = desktopSize.isFinite
        ? desktopSize.clamp(16.0, maxLyricFontSize)
        : 22.0;
    _desktopLyricsOpacity =
        (_readDoublePreference(prefs, _desktopLyricsOpacityKey) ?? 1.0).clamp(
          0.2,
          1.0,
        );
    _desktopLyricsFontWeight =
        (_readPreference<int>(prefs, _desktopLyricsFontWeightKey) ?? 600).clamp(
          300,
          900,
        );
    _desktopLyricsOutlineEnabled =
        _readPreference<bool>(prefs, _desktopLyricsOutlineEnabledKey) ?? false;
    _desktopLyricsOutlineWidth =
        (_readDoublePreference(prefs, _desktopLyricsOutlineWidthKey) ?? 1.15)
            .clamp(0.5, 4.0);
    _desktopLyricsOutlineColor =
        _readPreference<int>(prefs, _desktopLyricsOutlineColorKey) ??
        0xFFFFFFFF;
    _desktopLyricsOutlineOpacity =
        (_readDoublePreference(prefs, _desktopLyricsOutlineOpacityKey) ?? 1.0)
            .clamp(0.1, 1.0);
    _desktopLyricsAutoSize =
        _readPreference<bool>(prefs, _desktopLyricsAutoSizeKey) ?? false;
    _desktopLyricsMaxLines =
        (_readPreference<int>(prefs, _desktopLyricsMaxLinesKey) ?? 3).clamp(
          1,
          6,
        );
    _desktopLyricsMinFontSize =
        (_readDoublePreference(prefs, _desktopLyricsMinFontSizeKey) ?? 12)
            .clamp(8, 40);
    _desktopLyricsTransition =
        _readPreference<bool>(prefs, _desktopLyricsTransitionKey) ?? true;
    _desktopLyricsKaraoke =
        _readPreference<bool>(prefs, _desktopLyricsKaraokeKey) ?? false;
    _desktopLyricsHighlightColor = _readPreference<int>(
      prefs,
      _desktopLyricsHighlightColorKey,
    );
    final desktopAlignment = _readPreference<String>(
      prefs,
      _desktopLyricsAlignmentKey,
    );
    _desktopLyricsAlignment =
        const [TextAlign.left, TextAlign.center, TextAlign.right].firstWhere(
          (a) => a.name == desktopAlignment,
          orElse: () => TextAlign.center,
        );
    if (_enableLoudness && _enableReplayGain) {
      _enableReplayGain = false;
      await prefs.setBool(_enableReplayGainKey, false);
    }

    // 加载隐藏页面设置
    final hiddenPagesList = _readPreference<List<String>>(
      prefs,
      _hiddenPagesKey,
    );
    if (hiddenPagesList != null) {
      _hiddenPages = hiddenPagesList;
    }

    // 加载艺术家分隔符设置
    final separatorsList = _readPreference<List<String>>(
      prefs,
      _artistSeparatorsKey,
    );
    if (separatorsList != null) {
      _artistSeparators = List.of(separatorsList);
    }
    if (_readPreference<bool>(prefs, _artistSlashDefaultsMigratedKey) != true) {
      final usesLegacyDefaults =
          separatorsList != null &&
          separatorsList.length == legacyArtistSeparators.length &&
          legacyArtistSeparators.every(separatorsList.contains);
      if (usesLegacyDefaults) {
        _artistSeparators = List.of(defaultArtistSeparators);
        await prefs.setStringList(_artistSeparatorsKey, _artistSeparators);
      }
      await prefs.setBool(_artistSlashDefaultsMigratedKey, true);
    }

    final alignmentString = _readPreference<String>(prefs, _lyricAlignmentKey);
    _lyricAlignment = alignmentString != null
        ? TextAlign.values.firstWhere(
            (e) => e.toString() == alignmentString,
            orElse: () => TextAlign.left,
          )
        : TextAlign.left;

    _enableGlobalHotkeys =
        _readPreference<bool>(prefs, _enableGlobalHotkeysKey) ?? true;
    _playPauseHotKey = _parseHotKey(
      _readPreference<String>(prefs, _playPauseHotKeyKey),
      'play_pause',
    );
    _nextTrackHotKey = _parseHotKey(
      _readPreference<String>(prefs, _nextTrackHotKeyKey),
      'next_track',
    );
    _prevTrackHotKey = _parseHotKey(
      _readPreference<String>(prefs, _prevTrackHotKeyKey),
      'prev_track',
    );
    _volumeUpHotKey = _parseHotKey(
      _readPreference<String>(prefs, _volumeUpHotKeyKey),
      'volume_up',
    );
    _volumeDownHotKey = _parseHotKey(
      _readPreference<String>(prefs, _volumeDownHotKeyKey),
      'volume_down',
    );

    notifyListeners(); // 读取完毕后刷新界面
  }

  void setMaxLinesPerLyric(int value) async {
    _maxLinesPerLyric = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsKey, value);
  }

  void setFontSize(
    double size, {
    double maximum = maxPlaybackLyricFontSize,
  }) async {
    previewFontSize(size, maximum: maximum);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontSizeKey, _fontSize);
  }

  /// 更新歌词字号但暂不写入磁盘，供连续缩放手势预览使用。
  void previewFontSize(
    double size, {
    double maximum = maxPlaybackLyricFontSize,
  }) {
    final next = normalizedLyricFontSize(size, maximum: maximum);
    if ((_fontSize - next).abs() < 0.01) return;
    _fontSize = next;
    notifyListeners();
  }

  void setLyricAlignment(TextAlign alignment) async {
    _lyricAlignment = alignment;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lyricAlignmentKey, alignment.toString());
  }

  void setUseBlurBackground(bool value) async {
    _useBlurBackground = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_useBlurBackgroundKey, value);
  }

  Future<void> setUseDynamicColor(bool value) async {
    if (_useDynamicColor != value) {
      _useDynamicColor = value;
      notifyListeners();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_useDynamicColorKey, value);
    }
  }

  Future<void> setDisableHomeThemeColor(bool value) async {
    if (_disableHomeThemeColor == value) return;
    _disableHomeThemeColor = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_disableHomeThemeColorKey, value);
  }

  void setEnableOnlineLyrics(bool value) async {
    _enableOnlineLyrics = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableOnlineLyricsKey, value);
  }

  Future<void> setEnableLyricTranslation(bool value) async {
    if (_enableLyricTranslation == value) return;
    _enableLyricTranslation = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableLyricTranslationKey, value);
  }

  Future<void> setEnableLyricSourceFallback(bool value) async {
    if (_enableLyricSourceFallback == value) return;
    _enableLyricSourceFallback = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableLyricSourceFallbackKey, value);
  }

  Future<void> setEnableTimedLyricSourceFallback(bool value) async {
    if (_enableTimedLyricSourceFallback == value) return;
    _enableTimedLyricSourceFallback = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableTimedLyricSourceFallbackKey, value);
  }

  void setLyricVerticalSpacing(double value) async {
    _lyricVerticalSpacing = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_lyricVerticalSpacingKey, value);
  }

  void setPrimaryLyricSource(String value) async {
    _primaryLyricSource = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_primaryLyricSourceKey, value);
  }

  void setSecondaryLyricSource(String value) async {
    _secondaryLyricSource = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_secondaryLyricSourceKey, value);
  }

  void setAllowAnyFormat(bool value) async {
    _allowAnyFormat = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_allowAnyFormatKey, value);
  }

  void setForceSingleLineLyric(bool value) async {
    _forceSingleLineLyric = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_forceSingleLineLyricKey, value);
  }

  void setAddLyricPadding(bool value) async {
    _addLyricPadding = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_addLyricPaddingKey, value);
  }

  void setAutoAdjustLyricLayout(bool value) async {
    _autoAdjustLyricLayout = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoAdjustLyricLayoutKey, value);
  }

  Future<void> setArtistSeparators(List<String> separators) async {
    _artistSeparators = List.of(separators);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    // 使用字符串列表而不是用逗号连接的字符串，避免与分隔符冲突
    await prefs.setStringList(_artistSeparatorsKey, separators);
    await prefs.setBool(_artistSlashDefaultsMigratedKey, true);
  }

  void setMinimizeToTray(bool value) async {
    _minimizeToTray = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_minimizeToTrayKey, value);
  }

  void setEnableLyricBlur(bool value) async {
    _enableLyricBlur = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableLyricBlurKey, value);
  }

  Future<void> setLyricScrollEffect(LyricScrollEffect value) async {
    if (_lyricScrollEffect == value) return;
    _lyricScrollEffect = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lyricScrollEffectKey, value.name);
  }

  Future<void> setEnableLyricElasticScroll(bool value) => setLyricScrollEffect(
    value ? LyricScrollEffect.elastic : LyricScrollEffect.standard,
  );

  Future<void> setEnableKaraokeLyrics(bool value) async {
    if (_enableKaraokeLyrics == value) return;
    _enableKaraokeLyrics = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableKaraokeLyricsKey, value);
  }

  Future<void> setPlaybackImmersiveEnabled(bool value) async {
    if (_playbackImmersiveEnabled == value) return;
    _playbackImmersiveEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_playbackImmersiveEnabledKey, value);
  }

  Future<void> setPlaybackCoverScale(double value) async {
    if (value != 1 && value != .9 && value != .8) return;
    if (_playbackCoverScale == value) return;
    _playbackCoverScale = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_playbackCoverScaleKey, value);
  }

  Future<void> setSmoothKaraokeMotion(bool value) async {
    if (_smoothKaraokeMotion == value) return;
    _smoothKaraokeMotion = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('smoothKaraokeMotion414', value);
  }

  Future<void> setKaraokeLyricsMode(KaraokeLyricsMode value) async {
    if (_karaokeLyricsMode == value) return;
    _karaokeLyricsMode = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_karaokeLyricsModeKey, value.name);
  }

  Future<void> setSleepTimerFinishCurrentTrack(bool value) async {
    if (_sleepTimerFinishCurrentTrack == value) return;
    _sleepTimerFinishCurrentTrack = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_sleepTimerFinishCurrentTrackKey, value);
  }

  Future<void> setHighlightActiveLyric(bool value) async {
    if (_highlightActiveLyric == value) return;
    _highlightActiveLyric = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_highlightActiveLyricKey, value);
  }

  Future<void> setActiveLyricHighlightColor(int value) async {
    final opaque = 0xFF000000 | (value & 0xFFFFFF);
    if (_activeLyricHighlightColor == opaque) return;
    _activeLyricHighlightColor = opaque;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_activeLyricHighlightColorKey, opaque);
  }

  void setLyricFontWeightIndex(int value) async {
    final next = value.clamp(0, 8).toInt();
    if (_lyricFontWeightIndex == next) return;
    _lyricFontWeightIndex = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lyricFontWeightKey, next);
  }

  void setShowTaskbarProgress(bool value) async {
    _showTaskbarProgress = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showTaskbarProgressKey, value);
  }

  void setShowAlbumName(bool value) async {
    _showAlbumName = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showAlbumNameKey, value);
  }

  void setHiddenPages(List<String> hiddenPages) async {
    // 确保歌单和设置不会被隐藏
    final filteredHiddenPages = hiddenPages
        .where((page) => page != '歌单' && page != '设置')
        .toList();

    _hiddenPages = filteredHiddenPages;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_hiddenPagesKey, filteredHiddenPages);
  }

  void setEnableDynamicBackground(bool value) async {
    _enableDynamicBackground = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableDynamicBackgroundKey, value);
  }

  void setAudioDevice(String name, String desc) async {
    _audioDeviceIsAuto = false;
    _audioDeviceName = name;
    _audioDeviceDesc = desc;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_audioDeviceIsAutoKey, false);
    await prefs.setString(_audioDeviceNameKey, name);
    await prefs.setString(_audioDeviceDescKey, desc);
  }

  void setAudioDeviceToAuto() async {
    _audioDeviceIsAuto = true;
    _audioDeviceName = null;
    _audioDeviceDesc = null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_audioDeviceIsAutoKey, true);
    await prefs.remove(_audioDeviceNameKey);
    await prefs.remove(_audioDeviceDescKey);
  }

  void setIgnorePlaybackErrors(bool value) async {
    _ignorePlaybackErrors = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_ignorePlaybackErrorsKey, value);
  }

  Future<void> setPauseOnAudioInterruption(bool value) async {
    if (_pauseOnAudioInterruption == value) return;
    _pauseOnAudioInterruption = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pauseOnAudioInterruptionKey, value);
  }

  void setPreferExternalLyrics(bool value) async {
    _preferExternalLyrics = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_preferExternalLyricsKey, value);
  }

  void setEnableLoudness(bool value) async {
    _enableLoudness = value;
    if (value) {
      _enableReplayGain = false;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableLoudnessKey, value);
    if (value) {
      await prefs.setBool(_enableReplayGainKey, false);
    }
  }

  void setEnableReplayGain(bool value) async {
    _enableReplayGain = value;
    if (value) {
      _enableLoudness = false;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableReplayGainKey, value);
    if (value) {
      await prefs.setBool(_enableLoudnessKey, false);
    }
  }

  void setEnableGaplessPlayback(bool value) async {
    _enableGaplessPlayback = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableGaplessPlaybackKey, value);
  }

  void setShowAudioAnalysis(bool value) async {
    _showAudioAnalysis = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showAudioAnalysisKey, value);
  }

  Future<void> setHomeThemeImage(String? path, {bool? enabled}) async {
    _homeThemeImagePath = path;
    _homeThemeImageEnabled = enabled ?? (path != null && path.isNotEmpty);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (path == null || path.isEmpty) {
      await prefs.remove(_homeThemeImagePathKey);
    } else {
      await prefs.setString(_homeThemeImagePathKey, path);
    }
    await prefs.setBool(_homeThemeImageEnabledKey, _homeThemeImageEnabled);
  }

  Future<void> setPlaybackThemeImage(String? path, {bool? enabled}) async {
    _playbackThemeImagePath = path;
    _playbackThemeImageEnabled = enabled ?? (path != null && path.isNotEmpty);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (path == null || path.isEmpty) {
      await prefs.remove(_playbackThemeImagePathKey);
    } else {
      await prefs.setString(_playbackThemeImagePathKey, path);
    }
    await prefs.setBool(
      _playbackThemeImageEnabledKey,
      _playbackThemeImageEnabled,
    );
  }

  Future<void> setHomeThemeImageEnabled(bool value) async {
    _homeThemeImageEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_homeThemeImageEnabledKey, value);
  }

  Future<void> setPlaybackThemeImageEnabled(bool value) async {
    _playbackThemeImageEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_playbackThemeImageEnabledKey, value);
  }

  Future<void> setHomeThemeImageDim(double value) async {
    _homeThemeImageDim = value.clamp(0.2, 0.9);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_homeThemeImageDimKey, _homeThemeImageDim);
  }

  Future<void> setPlaybackThemeImageDim(double value) async {
    _playbackThemeImageDim = value.clamp(0.2, 0.9);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_playbackThemeImageDimKey, _playbackThemeImageDim);
  }

  Future<void> setHomeThemeImageBlur(double value) async {
    _homeThemeImageBlur = value.clamp(0.0, 40.0);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_homeThemeImageBlurKey, _homeThemeImageBlur);
  }

  Future<void> setPlaybackThemeImageBlur(double value) async {
    _playbackThemeImageBlur = value.clamp(0.0, 40.0);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_playbackThemeImageBlurKey, _playbackThemeImageBlur);
  }

  Future<void> setPlaybackLyricGlowEnabled(bool value) async {
    if (_playbackLyricGlowEnabled == value) return;
    _playbackLyricGlowEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_playbackLyricGlowEnabledKey, value);
  }

  Future<void> setPlaybackLyricGlowRadius(double value) async {
    final next = value.clamp(2.0, 20.0);
    if ((_playbackLyricGlowRadius - next).abs() < 0.01) return;
    _playbackLyricGlowRadius = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(
      _playbackLyricGlowRadiusKey,
      _playbackLyricGlowRadius,
    );
  }

  Future<void> setHomeAlbumArtBackgroundDim(double value) async {
    _homeAlbumArtBackgroundDim = value.clamp(0.2, 0.9);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(
      _homeAlbumArtBackgroundDimKey,
      _homeAlbumArtBackgroundDim,
    );
  }

  Future<void> setPlaybackAlbumArtBackgroundDim(double value) async {
    _playbackAlbumArtBackgroundDim = value.clamp(0.2, 0.9);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(
      _playbackAlbumArtBackgroundDimKey,
      _playbackAlbumArtBackgroundDim,
    );
  }

  Future<void> setHomeAlbumArtBackgroundBlur(double value) async {
    _homeAlbumArtBackgroundBlur = value.clamp(0.0, 40.0);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(
      _homeAlbumArtBackgroundBlurKey,
      _homeAlbumArtBackgroundBlur,
    );
  }

  Future<void> setPlaybackAlbumArtBackgroundBlur(double value) async {
    _playbackAlbumArtBackgroundBlur = value.clamp(0.0, 40.0);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(
      _playbackAlbumArtBackgroundBlurKey,
      _playbackAlbumArtBackgroundBlur,
    );
  }

  Future<void> setFollowAlbumArtOnHome(bool value) async {
    if (_followAlbumArtOnHome == value) return;
    _followAlbumArtOnHome = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_followAlbumArtOnHomeKey, value);
  }

  Future<void> setFollowAlbumArtOnPlayback(bool value) async {
    if (_followAlbumArtOnPlayback == value) return;
    _followAlbumArtOnPlayback = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_followAlbumArtOnPlaybackKey, value);
  }

  Future<void> setPlaybackArtworkBackgroundStyle(
    PlaybackArtworkBackgroundStyle value,
  ) async {
    if (_playbackArtworkBackgroundStyle == value) return;
    _playbackArtworkBackgroundStyle = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_playbackArtworkBackgroundStyleKey, value.name);
  }

  Future<void> setFluidBackgroundQuality(FluidBackgroundQuality value) async {
    if (_fluidBackgroundQuality == value) return;
    _fluidBackgroundQuality = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_fluidBackgroundQualityKey, value.name);
  }

  Future<void> setLibraryViewMode(LibraryViewMode value) async {
    if (_libraryViewMode == value) return;
    _libraryViewMode = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_libraryViewModeKey, value.name);
  }

  Future<void> setPlaylistViewMode(PlaylistViewMode value) async {
    if (_playlistViewMode == value) return;
    _playlistViewMode = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_playlistViewModeKey, value.name);
  }

  Future<void> setArtistGroupGridView(bool value) async {
    await setArtistGroupViewMode(
      value ? GroupViewMode.indexedGrid : GroupViewMode.list,
    );
  }

  Future<void> setAlbumGroupGridView(bool value) async {
    await setAlbumGroupViewMode(
      value ? GroupViewMode.indexedGrid : GroupViewMode.list,
    );
  }

  Future<void> setArtistGroupViewMode(GroupViewMode value) async {
    if (_artistGroupViewMode == value) return;
    _artistGroupViewMode = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_artistGroupViewModeKey, value.name);
    await prefs.setBool(_artistGroupGridViewKey, value != GroupViewMode.list);
  }

  Future<void> setAlbumGroupViewMode(GroupViewMode value) async {
    if (_albumGroupViewMode == value) return;
    _albumGroupViewMode = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_albumGroupViewModeKey, value.name);
    await prefs.setBool(_albumGroupGridViewKey, value != GroupViewMode.list);
  }

  Future<void> setArtistGroupSort({
    required GroupCollectionSortMode mode,
    required bool descending,
  }) async {
    if (_artistGroupSortMode == mode &&
        _artistGroupSortDescending == descending) {
      return;
    }
    _artistGroupSortMode = mode;
    _artistGroupSortDescending = descending;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_artistGroupSortModeKey, mode.name);
    await prefs.setBool(_artistGroupSortDescendingKey, descending);
  }

  Future<void> setAlbumGroupSort({
    required GroupCollectionSortMode mode,
    required bool descending,
  }) async {
    if (_albumGroupSortMode == mode &&
        _albumGroupSortDescending == descending) {
      return;
    }
    _albumGroupSortMode = mode;
    _albumGroupSortDescending = descending;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_albumGroupSortModeKey, mode.name);
    await prefs.setBool(_albumGroupSortDescendingKey, descending);
  }

  Future<void> setGroupCoverPath({
    required bool artist,
    required String group,
    String? songPath,
  }) async {
    final values = artist
        ? Map<String, String>.from(_artistGroupCoverPaths)
        : Map<String, String>.from(_albumGroupCoverPaths);
    if (songPath == null || songPath.isEmpty) {
      values.remove(group);
    } else {
      values[group] = songPath;
    }
    if (artist) {
      _artistGroupCoverPaths = values;
    } else {
      _albumGroupCoverPaths = values;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      artist ? _artistGroupCoverPathsKey : _albumGroupCoverPathsKey,
      jsonEncode(values),
    );
  }

  static Map<String, String> _decodeStringMap(String? source) {
    if (source == null || source.isEmpty) return {};
    try {
      final decoded = jsonDecode(source);
      if (decoded is! Map<String, dynamic>) return {};
      return decoded.map(
        (key, value) => MapEntry(key, value is String ? value : ''),
      )..removeWhere((key, value) => value.isEmpty);
    } catch (_) {
      return {};
    }
  }

  Future<void> setDesktopLyricsEnabled(bool value) async {
    if (_desktopLyricsEnabled == value) return;
    _desktopLyricsEnabled = value;
    if (!value) _desktopLyricsLocked = false;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_desktopLyricsEnabledKey, value);
    if (!value) await prefs.setBool(_desktopLyricsLockedKey, false);
  }

  Future<void> setDesktopLyricsAutoSize(bool value) async {
    if (_desktopLyricsAutoSize == value) return;
    _desktopLyricsAutoSize = value;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool(
      _desktopLyricsAutoSizeKey,
      value,
    );
  }

  Future<void> setDesktopLyricsMaxLines(int value) async {
    final next = value.clamp(1, 6);
    if (_desktopLyricsMaxLines == next) return;
    _desktopLyricsMaxLines = next;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setInt(
      _desktopLyricsMaxLinesKey,
      next,
    );
  }

  Future<void> setDesktopLyricsMinFontSize(double value) async {
    if (!value.isFinite) return;
    final next = value.roundToDouble().clamp(8.0, 40.0);
    if (_desktopLyricsMinFontSize == next) return;
    _desktopLyricsMinFontSize = next;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setDouble(
      _desktopLyricsMinFontSizeKey,
      next,
    );
  }

  Future<void> setDesktopLyricsTransition(bool value) async {
    if (_desktopLyricsTransition == value) return;
    _desktopLyricsTransition = value;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool(
      _desktopLyricsTransitionKey,
      value,
    );
  }

  Future<void> setDesktopLyricsKaraoke(bool value) async {
    if (_desktopLyricsKaraoke == value) return;
    _desktopLyricsKaraoke = value;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool(
      _desktopLyricsKaraokeKey,
      value,
    );
  }

  Future<void> setDesktopLyricsHighlightColor(int? value) async {
    if (_desktopLyricsHighlightColor == value) return;
    _desktopLyricsHighlightColor = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.remove(_desktopLyricsHighlightColorKey);
    } else {
      await prefs.setInt(_desktopLyricsHighlightColorKey, value);
    }
  }

  Future<void> setDesktopLyricsAlignment(TextAlign value) async {
    if (!const [
          TextAlign.left,
          TextAlign.center,
          TextAlign.right,
        ].contains(value) ||
        _desktopLyricsAlignment == value) {
      return;
    }
    _desktopLyricsAlignment = value;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString(
      _desktopLyricsAlignmentKey,
      value.name,
    );
  }

  Future<void> setDesktopLyricsLocked(bool value) async {
    if (_desktopLyricsLocked == value) return;
    _desktopLyricsLocked = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_desktopLyricsLockedKey, value);
  }

  Future<void> setDesktopLyricsColor(int value) async {
    if (_desktopLyricsColor == value) return;
    _desktopLyricsColor = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_desktopLyricsColorKey, value);
  }

  Future<void> rememberDesktopLyricsCustomColor(int value) async {
    _desktopLyricsCustomColors
      ..remove(value)
      ..insert(0, value);
    if (_desktopLyricsCustomColors.length > 5) {
      _desktopLyricsCustomColors.removeRange(
        5,
        _desktopLyricsCustomColors.length,
      );
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _desktopLyricsCustomColorsKey,
      _desktopLyricsCustomColors
          .map((color) => color.toRadixString(16).padLeft(8, '0'))
          .toList(growable: false),
    );
  }

  Future<void> setDesktopLyricsFontSize(double value) async {
    final next = value.isFinite ? value.clamp(16.0, maxLyricFontSize) : 22.0;
    if ((_desktopLyricsFontSize - next).abs() < 0.01) return;
    _desktopLyricsFontSize = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_desktopLyricsFontSizeKey, next);
  }

  Future<void> setDesktopLyricsOpacity(double value) async {
    final next = value.clamp(0.2, 1.0);
    if ((_desktopLyricsOpacity - next).abs() < 0.01) return;
    _desktopLyricsOpacity = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_desktopLyricsOpacityKey, next);
  }

  Future<void> setDesktopLyricsFontWeight(int value) async {
    final next = ((value.clamp(300, 900) / 100).round() * 100)
        .clamp(300, 900)
        .toInt();
    if (_desktopLyricsFontWeight == next) return;
    _desktopLyricsFontWeight = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_desktopLyricsFontWeightKey, next);
  }

  Future<void> setDesktopLyricsOutlineEnabled(bool value) async {
    if (_desktopLyricsOutlineEnabled == value) return;
    _desktopLyricsOutlineEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_desktopLyricsOutlineEnabledKey, value);
  }

  Future<void> setDesktopLyricsOutlineWidth(double value) async {
    final next = value.clamp(0.5, 4.0);
    if ((_desktopLyricsOutlineWidth - next).abs() < 0.01) return;
    _desktopLyricsOutlineWidth = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_desktopLyricsOutlineWidthKey, next);
  }

  Future<void> setDesktopLyricsOutlineColor(int value) async {
    if (_desktopLyricsOutlineColor == value) return;
    _desktopLyricsOutlineColor = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_desktopLyricsOutlineColorKey, value);
  }

  Future<void> setDesktopLyricsOutlineOpacity(double value) async {
    final next = value.clamp(0.1, 1.0);
    if ((_desktopLyricsOutlineOpacity - next).abs() < 0.01) return;
    _desktopLyricsOutlineOpacity = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_desktopLyricsOutlineOpacityKey, next);
  }

  HotKey? _parseHotKey(String? jsonStr, String type) {
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final Map<String, dynamic> json = jsonDecode(jsonStr);
        return HotKey.fromJson(json);
      } catch (e) {
        // Fallback to default
      }
    }
    return _getDefaultHotKey(type);
  }

  HotKey _getDefaultHotKey(String type) {
    switch (type) {
      case 'play_pause':
        return HotKey(
          key: PhysicalKeyboardKey.space,
          modifiers: [HotKeyModifier.control, HotKeyModifier.alt],
          scope: HotKeyScope.system,
          identifier: 'play_pause',
        );
      case 'next_track':
        return HotKey(
          key: PhysicalKeyboardKey.arrowRight,
          modifiers: [HotKeyModifier.control, HotKeyModifier.alt],
          scope: HotKeyScope.system,
          identifier: 'next_track',
        );
      case 'prev_track':
        return HotKey(
          key: PhysicalKeyboardKey.arrowLeft,
          modifiers: [HotKeyModifier.control, HotKeyModifier.alt],
          scope: HotKeyScope.system,
          identifier: 'prev_track',
        );
      case 'volume_up':
        return HotKey(
          key: PhysicalKeyboardKey.arrowUp,
          modifiers: [HotKeyModifier.control, HotKeyModifier.alt],
          scope: HotKeyScope.system,
          identifier: 'volume_up',
        );
      case 'volume_down':
        return HotKey(
          key: PhysicalKeyboardKey.arrowDown,
          modifiers: [HotKeyModifier.control, HotKeyModifier.alt],
          scope: HotKeyScope.system,
          identifier: 'volume_down',
        );
      default:
        throw ArgumentError('Invalid hotkey type');
    }
  }

  Future<void> setEnableGlobalHotkeys(bool value) async {
    _enableGlobalHotkeys = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enableGlobalHotkeysKey, value);
  }

  Future<void> setHotKey(String type, HotKey? hotKey) async {
    final prefs = await SharedPreferences.getInstance();
    final String key;
    switch (type) {
      case 'play_pause':
        _playPauseHotKey = hotKey;
        key = _playPauseHotKeyKey;
        break;
      case 'next_track':
        _nextTrackHotKey = hotKey;
        key = _nextTrackHotKeyKey;
        break;
      case 'prev_track':
        _prevTrackHotKey = hotKey;
        key = _prevTrackHotKeyKey;
        break;
      case 'volume_up':
        _volumeUpHotKey = hotKey;
        key = _volumeUpHotKeyKey;
        break;
      case 'volume_down':
        _volumeDownHotKey = hotKey;
        key = _volumeDownHotKeyKey;
        break;
      default:
        return;
    }
    notifyListeners();
    if (hotKey != null) {
      await prefs.setString(key, jsonEncode(hotKey.toJson()));
    } else {
      await prefs.remove(key);
    }
  }

  Future<void> resetToDefaultHotKeys() async {
    final prefs = await SharedPreferences.getInstance();
    _playPauseHotKey = _getDefaultHotKey('play_pause');
    _nextTrackHotKey = _getDefaultHotKey('next_track');
    _prevTrackHotKey = _getDefaultHotKey('prev_track');
    _volumeUpHotKey = _getDefaultHotKey('volume_up');
    _volumeDownHotKey = _getDefaultHotKey('volume_down');
    notifyListeners();
    await prefs.setString(
      _playPauseHotKeyKey,
      jsonEncode(_playPauseHotKey!.toJson()),
    );
    await prefs.setString(
      _nextTrackHotKeyKey,
      jsonEncode(_nextTrackHotKey!.toJson()),
    );
    await prefs.setString(
      _prevTrackHotKeyKey,
      jsonEncode(_prevTrackHotKey!.toJson()),
    );
    await prefs.setString(
      _volumeUpHotKeyKey,
      jsonEncode(_volumeUpHotKey!.toJson()),
    );
    await prefs.setString(
      _volumeDownHotKeyKey,
      jsonEncode(_volumeDownHotKey!.toJson()),
    );
  }
}
