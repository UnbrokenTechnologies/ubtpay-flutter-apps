import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/models.dart';
import '../../data/providers/app_providers.dart';
import '../../shared/widgets/brand_cards.dart';

class KycScreen extends ConsumerStatefulWidget {
  const KycScreen({super.key});

  @override
  ConsumerState<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends ConsumerState<KycScreen> {
  static const int _maxBytes = 5 * 1024 * 1024;
  KycDocType _docType = KycDocType.aadhaar;
  final _numberCtrl = TextEditingController();
  String? _frontName;
  Uint8List? _frontBytes;
  String? _backName;
  Uint8List? _backBytes;
  bool _submitting = false;

  @override
  void dispose() {
    _numberCtrl.dispose();
    super.dispose();
  }

  bool get _numberValid {
    final val = _numberCtrl.text.trim().toUpperCase();
    if (_docType == KycDocType.aadhaar) {
      return RegExp(r'^\d{12}$').hasMatch(val);
    }
    if (_docType == KycDocType.pan) {
      return RegExp(r'^[A-Z]{5}\d{4}[A-Z]$').hasMatch(val);
    }
    return val.length >= 5;
  }

  Future<void> _pickFile({required bool isFront}) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'pdf'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) return;
    if (bytes.length > _maxBytes) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('File must be under 5 MB')));
      return;
    }
    setState(() {
      if (isFront) {
        _frontName = file.name;
        _frontBytes = bytes;
      } else {
        _backName = file.name;
        _backBytes = bytes;
      }
    });
  }

  Future<void> _submit() async {
    if (_frontBytes == null ||
        _frontName == null ||
        !_numberValid ||
        _submitting) {
      return;
    }
    setState(() => _submitting = true);
    try {
      await ref
          .read(billPayRepositoryProvider)
          .submitKycDocument(
            docType: _docType,
            documentNumber: _numberCtrl.text,
            frontFileName: _frontName!,
            frontBytes: _frontBytes!,
            backFileName: _backName,
            backBytes: _backBytes,
          );
      _numberCtrl.clear();
      setState(() {
        _frontName = null;
        _frontBytes = null;
        _backName = null;
        _backBytes = null;
      });
      ref.invalidate(kycDocumentsProvider);
      ref.invalidate(profileProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Document submitted for verification')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider).valueOrNull;
    final docsAsync = ref.watch(kycDocumentsProvider);
    final status = profile?.kycStatus ?? KycStatus.notStarted;

    Color statusColor(KycStatus s) {
      switch (s) {
        case KycStatus.verified:
          return UbtColors.accentDeep;
        case KycStatus.pending:
          return UbtColors.warning;
        case KycStatus.rejected:
          return UbtColors.destructive;
        case KycStatus.notStarted:
          return UbtColors.primary;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('KYC verification')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.verified_user_outlined,
                  color: statusColor(status),
                ),
                title: Row(
                  children: [
                    const Text(
                      'Status: ',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    StatusPill(label: status.label, color: statusColor(status)),
                  ],
                ),
                subtitle: Text(
                  status == KycStatus.verified
                      ? 'Your identity is verified. Wallet payments unlocked.'
                      : 'Upload a clear identity document (JPG, PNG, WEBP or PDF up to 5 MB).',
                ),
              ),
            ),
            const SizedBox(height: 16),

            if (status != KycStatus.verified)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Upload a document',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<KycDocType>(
                        initialValue: _docType,
                        decoration: const InputDecoration(
                          labelText: 'Document type',
                        ),
                        items: KycDocType.values
                            .map(
                              (d) => DropdownMenuItem(
                                value: d,
                                child: Text(d.label),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() {
                          _docType = v ?? KycDocType.aadhaar;
                          _numberCtrl.clear();
                          _backName = null;
                          _backBytes = null;
                        }),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _numberCtrl,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: 24,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Document number',
                          hintText: _docType == KycDocType.pan
                              ? 'ABCDE1234F'
                              : 'Enter number',
                          errorText:
                              (_numberCtrl.text.isNotEmpty && !_numberValid)
                              ? 'Enter a valid ${_docType.label.toLowerCase()} number'
                              : null,
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => _pickFile(isFront: true),
                        icon: const Icon(Icons.upload_file_outlined),
                        label: Text(
                          _frontName ?? 'Choose front side (required)',
                        ),
                      ),
                      if (_docType.needsBack) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => _pickFile(isFront: false),
                          icon: const Icon(Icons.upload_file_outlined),
                          label: Text(
                            _backName ?? 'Choose back side (optional)',
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed:
                            (_frontBytes != null &&
                                _numberValid &&
                                !_submitting)
                            ? _submit
                            : null,
                        child: const Text('Submit for verification'),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 18),

            const SectionHeader(title: 'Submitted documents'),
            const SizedBox(height: 8),
            docsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorRetryCard(
                message: 'Could not load documents: $e',
                onRetry: () => ref.invalidate(kycDocumentsProvider),
              ),
              data: (docs) {
                if (docs.isEmpty) {
                  return const EmptyStateCard(
                    icon: Icons.description_outlined,
                    title: 'No documents yet',
                  );
                }
                return Column(
                  children: [
                    for (final doc in docs)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            title: Text(
                              '${doc.docType.label} · ${doc.documentNumber}',
                            ),
                            subtitle: Text(
                              'Submitted ${UbtFormatters.dateTime(doc.submittedAt)}'
                              '${doc.reviewerNote != null ? '\nNote: ${doc.reviewerNote}' : ''}',
                            ),
                            trailing: Wrap(
                              spacing: 4,
                              children: [
                                IconButton(
                                  tooltip: 'Open front',
                                  icon: const Icon(Icons.open_in_new, size: 18),
                                  onPressed: () async {
                                    final url = await ref
                                        .read(billPayRepositoryProvider)
                                        .getKycSignedUrl(doc.frontPath);
                                    await launchUrl(
                                      Uri.parse(url),
                                      mode: LaunchMode.externalApplication,
                                    );
                                  },
                                ),
                                if (doc.status == KycStatus.pending)
                                  IconButton(
                                    tooltip: 'Remove',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: UbtColors.destructive,
                                      size: 18,
                                    ),
                                    onPressed: () async {
                                      await ref
                                          .read(billPayRepositoryProvider)
                                          .deleteKycDocument(doc);
                                      ref.invalidate(kycDocumentsProvider);
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
