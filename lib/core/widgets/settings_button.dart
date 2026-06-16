import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_settings.dart';

/// PopupMenu ໃນ AppBar ສຳລັບ toggle ພາສາ (ລາວ / ອັງກິດ) ແລະ theme.
/// ໃຊ້ງານ: ວາງໃນ `AppBar.actions`.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final settings  = context.watch<AppSettings>();
    final s         = settings.s;
    final themeMode = settings.themeMode;
    final scheme    = Theme.of(context).colorScheme;

    Widget check() => Icon(Icons.check, size: 16, color: scheme.primary);

    return PopupMenuButton<String>(
      icon: const Icon(Icons.settings),
      tooltip: s.language,
      onSelected: (value) {
        switch (value) {
          case 'lang_lo':
            context.read<AppSettings>().setLanguage('lo');
          case 'lang_en':
            context.read<AppSettings>().setLanguage('en');
          case 'theme_light':
            context.read<AppSettings>().setTheme(ThemeMode.light);
          case 'theme_dark':
            context.read<AppSettings>().setTheme(ThemeMode.dark);
          case 'theme_system':
            context.read<AppSettings>().setTheme(ThemeMode.system);
          case 'server_url':
            showDialog(
              context: context,
              builder: (_) => _ServerIpDialog(settings: context.read<AppSettings>()),
            );
        }
      },
      itemBuilder: (_) => [
        // ── ພາສາ ────────────────────────────────────────────────────────────
        PopupMenuItem<String>(
          enabled: false,
          child: Text(s.language,
              style: TextStyle(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.bold)),
        ),
        PopupMenuItem<String>(
          value: 'lang_lo',
          child: Row(children: [
            const Text('🇱🇦', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Text(s.langLao),
            const Spacer(),
            if (settings.langCode == 'lo') check(),
          ]),
        ),
        PopupMenuItem<String>(
          value: 'lang_en',
          child: Row(children: [
            const Text('🇬🇧', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Text(s.langEng),
            const Spacer(),
            if (settings.langCode == 'en') check(),
          ]),
        ),
        const PopupMenuDivider(),
        // ── Theme ────────────────────────────────────────────────────────────
        PopupMenuItem<String>(
          enabled: false,
          child: Text(s.theme,
              style: TextStyle(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.bold)),
        ),
        PopupMenuItem<String>(
          value: 'theme_light',
          child: Row(children: [
            const Icon(Icons.light_mode_outlined, size: 20),
            const SizedBox(width: 8),
            Text(s.themeLight),
            const Spacer(),
            if (themeMode == ThemeMode.light) check(),
          ]),
        ),
        PopupMenuItem<String>(
          value: 'theme_dark',
          child: Row(children: [
            const Icon(Icons.dark_mode_outlined, size: 20),
            const SizedBox(width: 8),
            Text(s.themeDark),
            const Spacer(),
            if (themeMode == ThemeMode.dark) check(),
          ]),
        ),
        PopupMenuItem<String>(
          value: 'theme_system',
          child: Row(children: [
            const Icon(Icons.brightness_auto_outlined, size: 20),
            const SizedBox(width: 8),
            Text(s.themeSystem),
            const Spacer(),
            if (themeMode == ThemeMode.system) check(),
          ]),
        ),
        const PopupMenuDivider(),
        // ── Server URL ───────────────────────────────────────────────────────
        PopupMenuItem<String>(
          value: 'server_url',
          child: Row(children: [
            Icon(Icons.wifi,
                size: 20,
                color: settings.serverIp.isNotEmpty ? Colors.green : null),
            const SizedBox(width: 8),
            Text(s.serverUrlLocal),
            const Spacer(),
            if (settings.serverIp.isNotEmpty)
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Colors.green,
                  shape: BoxShape.circle,
                ),
              ),
          ]),
        ),
      ],
    );
  }
}

// ── Server IP dialog ──────────────────────────────────────────────────────────

class _ServerIpDialog extends StatefulWidget {
  final AppSettings settings;
  const _ServerIpDialog({required this.settings});

  @override
  State<_ServerIpDialog> createState() => _ServerIpDialogState();
}

class _ServerIpDialogState extends State<_ServerIpDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.settings.serverIp);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    widget.settings.setServerIp(_ctrl.text);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings.s;
    final scheme = Theme.of(context).colorScheme;
    final typed = _ctrl.text.trim();

    return AlertDialog(
      title: Row(children: [
        Icon(Icons.wifi, color: scheme.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(s.serverUrlTitle)),
      ]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.serverUrlEnterIp,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          // ── IP-only input (http:// + :5000/api/v1 are added automatically) ──
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}), // refresh the live preview
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              hintText: s.serverUrlHint,
              prefixIcon: const Icon(Icons.lan_outlined),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          // ── Live URL preview — only when an IP is typed (never production) ──
          if (typed.isNotEmpty)
            Text(
              '${s.serverUrlCurrent}:\nhttp://$typed:5000/api/v1',
              style: TextStyle(fontSize: 11, color: scheme.primary),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.btnCancel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(s.btnSave),
        ),
      ],
    );
  }
}
