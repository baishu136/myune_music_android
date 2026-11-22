import 'package:flutter/material.dart';
import '../page/setting/settings_provider.dart';
import '../page/setting/theme_selection_screen.dart';
import '../theme/lyric_colors.dart';

class LyricHighlightColorSetting extends StatelessWidget {
  const LyricHighlightColorSetting({super.key, required this.settings});
  final SettingsProvider settings;

  @override
  Widget build(BuildContext context) {
    const presets = [0xFFFFFFFF, ...desktopLyricPresetColors];
    const names = ['纯白', '红色', '蓝色', '绿色', '金色', '紫色'];
    final selected = settings.activeLyricHighlightColor;
    final custom = !presets.contains(selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('高亮颜色', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (var index = 0; index < presets.length; index++)
              IconButton(
                tooltip: names[index],
                isSelected: selected == presets[index],
                onPressed: () =>
                    settings.setActiveLyricHighlightColor(presets[index]),
                icon: _dot(presets[index], false),
                selectedIcon: _dot(presets[index], true),
              ),
            IconButton(
              tooltip: '自定义颜色',
              onPressed: () async {
                final color = await showDialog<Color>(
                  context: context,
                  builder: (_) => AdobeColorPickerDialog(
                    initial: Color(selected),
                    title: '自定义高亮颜色',
                  ),
                );
                if (color != null && context.mounted) {
                  await settings.setActiveLyricHighlightColor(color.toARGB32());
                }
              },
              icon: custom ? _dot(selected, true) : const Icon(Icons.colorize),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _dot(int color, bool selected) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Color(color),
      border: Border.all(color: Colors.grey, width: 1),
    ),
    child: selected
        ? Icon(
            Icons.check,
            size: 18,
            color: Color(color).computeLuminance() > .45
                ? Colors.black
                : Colors.white,
          )
        : null,
  );
}
