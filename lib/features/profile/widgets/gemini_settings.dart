import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../design/colors.dart';
import '../../../design/typography.dart';
import '../../../services/kitchen_ai.dart';

class GeminiSettings extends StatefulWidget {
  const GeminiSettings({super.key});
  @override
  State<GeminiSettings> createState() => _GeminiSettingsState();
}

class _GeminiSettingsState extends State<GeminiSettings> {
  String? ending;
  String? error;
  bool ready = false;
  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    try {
      final value = await KitchenAi.ending;
      if (mounted) {
        setState(() {
          ending = value;
          ready = true;
          error = null;
        });
      }
    } on KitchenAiError catch (e) {
      if (mounted) {
        setState(() {
          error = e.message;
        });
      }
    }
  }

  Future<void> _manage() async {
    if (!ready) {
      await _read();
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: SproutColors.surface,
      showDragHandle: true,
      builder: (_) => _KeySheet(ending: ending),
    );
    if (mounted) await _read();
  }

  @override
  Widget build(BuildContext context) {
    final personal = ending != null;
    return Material(
      color: SproutColors.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _manage,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: SproutColors.butter,
                    foregroundColor: SproutColors.forestGreen,
                    child: Icon(Icons.auto_awesome_rounded),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Gemini AI', style: SproutTypography.bodyBold()),
                        Text(
                          !ready
                              ? 'Key settings'
                              : personal
                              ? 'Personal key •••• $ending'
                              : 'Shared allowance',
                          style: SproutTypography.caption(),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                error ??
                    (personal
                        ? 'Scans and translations use your Google project.'
                        : 'Add your own key to use your Google project’s quota.'),
                style: SproutTypography.small(),
              ),
              const SizedBox(height: 12),
              Text(
                error != null
                    ? 'Retry'
                    : personal
                    ? 'Manage key'
                    : 'Add a Gemini key',
                style: SproutTypography.bodyBold(color: SproutColors.accent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeySheet extends StatefulWidget {
  final String? ending;
  const _KeySheet({required this.ending});
  @override
  State<_KeySheet> createState() => _KeySheetState();
}

class _KeySheetState extends State<_KeySheet> {
  final input = TextEditingController();
  bool busy = false;
  String? error;
  static const studio = 'https://aistudio.google.com/apikey';
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _openStudio() async {
    try {
      if (await launchUrl(
        Uri.parse(studio),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => error = 'Open $studio in your browser.');
  }

  Future<void> _submit({bool remove = false}) async {
    if (busy) return;
    if (remove) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Use shared AI again?'),
          content: const Text(
            'This removes the key from this device. You can revoke it separately in Google AI Studio.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (remove) {
        await KitchenAi.remove();
      } else {
        await KitchenAi.save(input.text);
      }
      if (mounted) {
        input.clear();
        Navigator.pop(context);
      }
    } on KitchenAiError catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final personal = widget.ending != null;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          0,
          22,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Gemini API key', style: SproutTypography.h3()),
            const SizedBox(height: 8),
            Text(
              personal
                  ? 'Using •••• ${widget.ending}. A new key replaces it only after verification.'
                  : 'Shared AI allows up to 6 requests per 10 minutes per network address on verified Android devices, subject to availability.',
              style: SproutTypography.small(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: input,
              enabled: !busy,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: personal ? 'New API key' : 'Personal API key',
                prefixIcon: const Icon(Icons.key_rounded),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SelectableText(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: busy ? null : () => _submit(),
                  icon: busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.verified_user_outlined, size: 18),
                  label: Text(busy ? 'Checking…' : 'Verify and save'),
                ),
                if (personal)
                  TextButton(
                    onPressed: busy ? null : () => _submit(remove: true),
                    child: const Text('Remove key'),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            DecoratedBox(
              decoration: BoxDecoration(
                color: SproutColors.accent.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'How to get a key',
                      style: SproutTypography.bodyBold(),
                    ),
                    for (final (i, line) in const [
                      'Open Google AI Studio and sign in with your Google account.',
                      'Select Create API key. Choose or create a project, then create the key.',
                      'Copy your key, paste it above and tap Verify and save.',
                    ].indexed)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: SproutColors.butter,
                              foregroundColor: SproutColors.forestGreen,
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(line, style: SproutTypography.body()),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _openStudio,
                      icon: const Icon(Icons.open_in_new_rounded, size: 17),
                      label: const Text('Open Google AI Studio'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Your key is kept in secure storage on this device and sent only to Google. Your project’s limits and any billing apply. Shared requests use Vercel. Google may review free-tier inputs. Avoid personal information.',
              style: SproutTypography.caption(),
            ),
          ],
        ),
      ),
    );
  }
}
