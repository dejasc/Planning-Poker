import 'package:flutter/material.dart';

class SettingsButton extends StatelessWidget {
  const SettingsButton({
    required this.isDarkMode,
    required this.onDarkModeChanged,
    required this.usePlayingCardStyle,
    required this.onPlayingCardStyleChanged,
    required this.useTShirtStyle,
    required this.onTShirtStyleChanged,
    required this.showPlayingCardStyle,
    required this.showTShirtStyle,
    super.key,
  });

  final bool isDarkMode;
  final ValueChanged<bool> onDarkModeChanged;
  final bool usePlayingCardStyle;
  final ValueChanged<bool> onPlayingCardStyleChanged;
  final bool useTShirtStyle;
  final ValueChanged<bool> onTShirtStyleChanged;
  final bool showPlayingCardStyle;
  final bool showTShirtStyle;

  void _showSettings(BuildContext context) {
    bool currentDarkMode = isDarkMode;
    bool currentPlayingCardStyle = usePlayingCardStyle;
    bool currentTShirtStyle = useTShirtStyle;

    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: const Text('Settings'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (showPlayingCardStyle)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Playing card style'),
                      subtitle: const Text(
                        'Use playing-card visuals for voting.',
                      ),
                      value: currentPlayingCardStyle,
                      onChanged: (bool value) {
                        currentPlayingCardStyle = value;
                        onPlayingCardStyleChanged(value);
                        setDialogState(() {});
                      },
                    ),
                  if (showTShirtStyle)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('T-Shirt style'),
                      subtitle: const Text(
                        'Use T-shirt visuals for the T-Shirt deck.',
                      ),
                      value: currentTShirtStyle,
                      onChanged: (bool value) {
                        currentTShirtStyle = value;
                        onTShirtStyleChanged(value);
                        setDialogState(() {});
                      },
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Dark mode'),
                    subtitle: const Text('Use a darker color theme.'),
                    value: currentDarkMode,
                    onChanged: (bool value) {
                      currentDarkMode = value;
                      onDarkModeChanged(value);
                      setDialogState(() {});
                    },
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () => _showSettings(context),
      icon: const Icon(Icons.settings_outlined),
      tooltip: 'Settings',
    );
  }
}
