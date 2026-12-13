import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/receipt_parser.dart';
import '../../providers/app_providers.dart';
import '../../services/receipt_ocr_service.dart';

class ReceiptImportScreen extends ConsumerStatefulWidget {
  const ReceiptImportScreen({super.key});

  @override
  ConsumerState<ReceiptImportScreen> createState() =>
      _ReceiptImportScreenState();
}

class _ReceiptImportScreenState extends ConsumerState<ReceiptImportScreen> {
  final _picker = ImagePicker();
  final _form = GlobalKey<FormState>();
  List<_EditableItem> _items = [];
  bool _reading = false;
  bool _saving = false;
  String? _feedback;

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    setState(() {
      _reading = true;
      _feedback = null;
    });
    try {
      final image = await _picker.pickImage(source: source);
      if (image == null || !mounted) return;
      final found = await const ReceiptOcrService().read(image.path);
      if (!mounted) return;
      for (final item in _items) {
        item.dispose();
      }
      setState(() {
        _items = found.map((item) => _EditableItem(item)).toList();
        if (found.isEmpty) {
          _feedback = 'No items with prices were detected. Try a clearer photo or add items below.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _feedback = 'Could not read that photo. Try another image.',
        );
      }
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _save() async {
    if (_form.currentState?.validate() != true) return;
    final selected = [
      for (final item in _items)
        if (item.selected)
          (name: item.name.text.trim(), quantity: item.quantity.text.trim()),
    ];
    if (selected.isEmpty) return;
    setState(() => _saving = true);
    try {
      await ref.read(pantryProvider.notifier).addPurchases(selected);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _feedback = 'Could not save the receipt. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _saving || _reading;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan a receipt')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                _items.isEmpty
                    ? 'Photograph the item names and prices. Sprout reads the receipt on your device.'
                    : 'Review the items and purchased quantities before adding them to your pantry.',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: busy ? null : () => _pick(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Take photo'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _pick(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Choose photo'),
                  ),
                ],
              ),
              if (_reading) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(
                  semanticsLabel: 'Reading receipt',
                ),
              ],
              if (_feedback case final message?)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Semantics(liveRegion: true, child: Text(message)),
                ),
              for (final item in _items)
                Padding(
                  key: ObjectKey(item),
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        semanticLabel: 'Include ${item.name.text}',
                        value: item.selected,
                        onChanged: busy
                            ? null
                            : (value) => setState(
                                () => item.selected = value ?? false,
                              ),
                      ),
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          controller: item.name,
                          enabled: !busy && item.selected,
                          decoration: const InputDecoration(labelText: 'Item'),
                          validator: (value) =>
                              item.selected && (value ?? '').trim().isEmpty
                              ? 'Enter an item name'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: item.quantity,
                          enabled: !busy && item.selected,
                          decoration: const InputDecoration(
                            labelText: 'Quantity',
                          ),
                          validator: (value) =>
                              item.selected && (value ?? '').trim().isEmpty
                              ? 'Enter a quantity'
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          _items.add(
                            _EditableItem((name: '', quantity: '1 item')),
                          );
                        }),
                  icon: const Icon(Icons.add),
                  label: const Text('Add item manually'),
                ),
              ),
              if (_items.any((item) => item.selected))
                FilledButton(
                  onPressed: busy ? null : _save,
                  child: Text(
                    _saving ? 'Saving…' : 'Add selected items to pantry',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditableItem {
  final TextEditingController name;
  final TextEditingController quantity;
  bool selected = true;

  _EditableItem(ReceiptItem item)
    : name = TextEditingController(text: item.name),
      quantity = TextEditingController(text: item.quantity);

  void dispose() {
    name.dispose();
    quantity.dispose();
  }
}
