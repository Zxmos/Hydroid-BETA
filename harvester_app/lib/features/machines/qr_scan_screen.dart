import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/models/qr_payload.dart';
import '../../shared/widgets/error_banner.dart';
import 'fleet_controller.dart';

class QrScanScreen extends ConsumerStatefulWidget {
  const QrScanScreen({super.key});

  @override
  ConsumerState<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends ConsumerState<QrScanScreen> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextEditingController _manualIdController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _pondController = TextEditingController();

  QrMachinePayload? _detectedPayload;
  String? _error;
  bool _pairing = false;
  int _step = 0;

  @override
  void dispose() {
    _scannerController.dispose();
    _manualIdController.dispose();
    _nameController.dispose();
    _pondController.dispose();
    super.dispose();
  }

  void _acceptPayload(QrMachinePayload payload) {
    setState(() {
      _detectedPayload = payload;
      _nameController.text = payload.suggestedName ?? '';
      _pondController.text = payload.suggestedPond ?? '';
      _error = null;
      _step = 1;
    });
  }

  void _onBarcodeDetect(BarcodeCapture capture) {
    if (_pairing || _step != 0) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null) continue;
      final parsed = QrMachinePayload.tryParse(raw);
      if (parsed != null) {
        _acceptPayload(parsed);
        return;
      }
    }
    setState(() {
      _error = 'Unrecognized QR code. Expected a HydroReap ID like FH-004.';
    });
  }

  void _submitManual() {
    final parsed = QrMachinePayload.tryParse(_manualIdController.text);
    if (parsed == null) {
      setState(() => _error = 'Enter a valid machine ID (e.g. FH-004).');
      return;
    }
    _acceptPayload(parsed);
  }

  Future<void> _pairMachine() async {
    final payload = _detectedPayload;
    if (payload == null || _pairing) return;
    setState(() {
      _pairing = true;
      _error = null;
    });

    final err = await ref
        .read(fleetProvider.notifier)
        .pairMachine(
          machineId: payload.machineId,
          name: _nameController.text.trim().isNotEmpty
              ? _nameController.text.trim()
              : payload.suggestedName,
          pond: _pondController.text.trim().isNotEmpty
              ? _pondController.text.trim()
              : payload.suggestedPond,
        );

    if (!mounted) return;
    setState(() {
      _pairing = false;
      if (err == null) {
        _step = 3;
      } else {
        _error = err;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final stepTitle = switch (_step) {
      0 => 'Scan QR Code',
      1 => 'App Reads ID',
      2 => 'Add / Connect Machine',
      _ => 'Successfully Connected',
    };
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'STEP ${_step + 1} OF 4 • QR PAIRING',
              style: const TextStyle(fontSize: 9, letterSpacing: 0.6),
            ),
            Text(
              stepTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () {
            if (_step > 0 && _step < 3) {
              setState(() {
                _step -= 1;
                _error = null;
              });
            } else {
              context.pop();
            }
          },
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            children: [
              _PairingProgress(step: _step),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: ErrorBanner(message: _error!),
                ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: switch (_step) {
                    0 => _buildScanner(colorScheme),
                    1 => _buildDetected(colorScheme),
                    2 => _buildConfirm(colorScheme),
                    _ => _buildSuccess(colorScheme),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScanner(ColorScheme colorScheme) {
    return ListView(
      key: const ValueKey('scan-step'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Container(
          height: 310,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colorScheme.secondary, width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: _scannerController,
                onDetect: _onBarcodeDetect,
                errorBuilder: (context, error) => ColoredBox(
                  color: colorScheme.surfaceContainerHighest,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.videocam_off_outlined,
                            color: colorScheme.secondary,
                            size: 38,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Camera unavailable. Enter the machine ID below to continue.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              IgnorePointer(
                child: Center(
                  child: Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: colorScheme.secondary.withValues(alpha: 0.9),
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.surface.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Point camera at harvester QR',
                          style: TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'TAP A DETECTED HARVESTER QR TAG',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colorScheme.onSurface.withValues(alpha: 0.72),
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Enter ID manually',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _manualIdController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          hintText: 'FH-004',
                          prefixIcon: Icon(Icons.qr_code_2),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _submitManual,
                      child: const Text('Continue'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetected(ColorScheme colorScheme) {
    final payload = _detectedPayload!;
    return ListView(
      key: const ValueKey('detected-step'),
      padding: const EdgeInsets.fromLTRB(16, 36, 16, 24),
      children: [
        const SizedBox(height: 34),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: colorScheme.secondary, width: 1.5),
            ),
            child: Icon(Icons.check, color: colorScheme.secondary, size: 42),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'MACHINE ID DETECTED',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colorScheme.secondary,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          payload.machineId,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          'QR format recognized • Hardware identity is not verified by this scan',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colorScheme.onSurface.withValues(alpha: 0.72),
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 22),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Expanded(child: Text('Detected pond / location')),
                Flexible(
                  child: Text(
                    payload.suggestedPond ?? 'Not provided',
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: () => setState(() => _step = 2),
          child: const Text('Continue'),
        ),
      ],
    );
  }

  Widget _buildConfirm(ColorScheme colorScheme) {
    final payload = _detectedPayload!;
    return ListView(
      key: const ValueKey('confirm-step'),
      padding: const EdgeInsets.fromLTRB(16, 40, 16, 24),
      children: [
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Icon(
                  Icons.directions_boat_filled_outlined,
                  color: colorScheme.secondary,
                  size: 34,
                ),
                const SizedBox(height: 8),
                const Text('Machine ID', style: TextStyle(fontSize: 11)),
                const SizedBox(height: 4),
                Text(
                  payload.machineId,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Machine Name (optional)',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _pondController,
          decoration: const InputDecoration(
            labelText: 'Pond / Sector (optional)',
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'This links the QR ID to your operator account. It does not pair or authenticate physical hardware.',
          style: TextStyle(
            color: colorScheme.onSurface.withValues(alpha: 0.72),
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _pairing ? null : _pairMachine,
          child: _pairing
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Connect Machine'),
        ),
      ],
    );
  }

  Widget _buildSuccess(ColorScheme colorScheme) {
    final payload = _detectedPayload!;
    final name = _nameController.text.trim().isEmpty
        ? payload.suggestedName ?? 'Harvester ${payload.machineId}'
        : _nameController.text.trim();
    return ListView(
      key: const ValueKey('success-step'),
      padding: const EdgeInsets.fromLTRB(16, 34, 16, 24),
      children: [
        const SizedBox(height: 18),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.secondary.withValues(alpha: 0.14),
              border: Border.all(color: colorScheme.secondary, width: 1.5),
            ),
            child: Icon(Icons.check, color: colorScheme.secondary, size: 42),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Successfully Connected!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          payload.machineId,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colorScheme.secondary,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(name, textAlign: TextAlign.center),
        const SizedBox(height: 14),
        Text(
          'The QR ID is now linked to your operator account. Hardware commands remain disabled.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colorScheme.onSurface.withValues(alpha: 0.72),
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => context.go(
            '/fleet/machine/${Uri.encodeComponent(payload.machineId)}',
          ),
          child: const Text('Open Machine Details'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => context.go('/fleet'),
          child: const Text('Go to Dashboard (My Machines)'),
        ),
      ],
    );
  }
}

class _PairingProgress extends StatelessWidget {
  const _PairingProgress({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Row(
        children: List.generate(
          4,
          (index) => Expanded(
            child: Container(
              height: 4,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: index <= step
                    ? colorScheme.secondary
                    : colorScheme.secondary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
