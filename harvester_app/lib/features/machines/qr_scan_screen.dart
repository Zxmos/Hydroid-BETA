import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/theme.dart';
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
  final TextEditingController _pondController = TextEditingController();

  bool _pairing = false;
  String? _error;

  @override
  void dispose() {
    _scannerController.dispose();
    _manualIdController.dispose();
    _pondController.dispose();
    super.dispose();
  }

  Future<void> _pairPayload(QrMachinePayload payload) async {
    if (_pairing) return;
    setState(() {
      _pairing = true;
      _error = null;
    });

    final err = await ref
        .read(fleetProvider.notifier)
        .pairMachine(
          machineId: payload.machineId,
          name: payload.suggestedName,
          pond: _pondController.text.trim().isNotEmpty
              ? _pondController.text.trim()
              : payload.suggestedPond,
        );

    if (!mounted) return;
    setState(() => _pairing = false);

    if (err != null) {
      setState(() => _error = err);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Paired ${payload.machineId} to your fleet.')),
    );
    context.pop();
  }

  void _onBarcodeDetect(BarcodeCapture capture) {
    if (_pairing) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null) continue;
      final parsed = QrMachinePayload.tryParse(raw);
      if (parsed != null) {
        _pairPayload(parsed);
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
      setState(() {
        _error = 'Enter a valid machine ID (e.g. FH-004).';
      });
      return;
    }
    _pairPayload(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pair Harvester QR')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_error != null) ...[
                ErrorBanner(message: _error!),
                const SizedBox(height: 12),
              ],
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 280,
                  child: RepaintBoundary(
                    child: MobileScanner(
                      controller: _scannerController,
                      onDetect: _onBarcodeDetect,
                      errorBuilder: (context, error) => ColoredBox(
                        color: HydroColors.deepNavy,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.videocam_off_outlined,
                                  color: HydroColors.iceSurface,
                                  size: 40,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Camera unavailable (${error.errorCode.name}). Use manual machine ID entry below.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Manual ID Fallback',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: HydroColors.deepNavy,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _manualIdController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Machine ID',
                          hintText: 'FH-004',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _pondController,
                        decoration: const InputDecoration(
                          labelText: 'Pond / Sector (optional)',
                          hintText: 'North Pond Sector A',
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: _pairing ? null : _submitManual,
                        icon: _pairing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.link),
                        label: const Text('Pair Harvester'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
