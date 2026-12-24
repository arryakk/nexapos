import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';

class StatusBanner extends StatelessWidget {
  const StatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.isOnline && auth.pendingSyncCount == 0) {
      return const SizedBox.shrink();
    }

    final isOffline = !auth.isOnline;
    return Material(
      color: isOffline ? Colors.amber.shade100 : Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(
              isOffline ? Icons.cloud_off_rounded : Icons.cloud_upload_rounded,
              size: 18,
              color: isOffline ? Colors.amber.shade900 : Colors.blue.shade800,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isOffline
                    ? 'Mode Offline: transaksi disimpan ke antrean lokal (${auth.pendingSyncCount} menunggu sinkron).'
                    : '${auth.pendingSyncCount} transaksi offline siap disinkronkan ke server.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isOffline ? Colors.amber.shade900 : Colors.blue.shade900,
                ),
              ),
            ),
            if (!isOffline && auth.pendingSyncCount > 0)
              TextButton(
                onPressed: () async {
                  final res = await auth.syncPendingTransactions();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Sinkron selesai: ${res.syncedCount} berhasil, ${res.failedCount} gagal.',
                      ),
                    ),
                  );
                },
                child: const Text('Sinkronkan'),
              ),
          ],
        ),
      ),
    );
  }
}
