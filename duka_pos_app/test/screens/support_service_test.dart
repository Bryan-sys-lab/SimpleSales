import 'dart:convert';

import 'package:duka_pos/screens/support_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('does not upload support entries created by older versions', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'support_tickets': <String>[
        jsonEncode(<String, Object?>{
          'id': 'legacy-1',
          'title': 'Old ticket',
          'description': 'Saved before support upload.',
          'createdAt': '2026-01-01T00:00:00.000Z',
          'status': 'open',
        }),
      ],
    });
    final uploads = <List<Map<String, dynamic>>>[];
    final service = SupportService(
      uploadBatch: (items) async {
        uploads.add(items);
        return items.map((item) => item['clientTicketId']! as String).toSet();
      },
      canUpload: () => true,
    );

    await service.ready;
    await service.syncPending();

    expect(uploads, isEmpty);
    expect(service.tickets.single.syncConsent, isFalse);
    expect(service.pendingSyncCount, 0);
    service.dispose();
  });

  test('queues failures, retries with the stable ID, and syncs status changes',
      () async {
    var attempt = 0;
    final uploads = <List<Map<String, dynamic>>>[];
    final service = SupportService(
      uploadBatch: (items) async {
        attempt++;
        uploads.add(items);
        if (attempt == 1) throw StateError('offline');
        return items.map((item) => item['clientTicketId']! as String).toSet();
      },
      canUpload: () => true,
    );
    await service.ready;

    await service.fileTicket(
      title: 'Printer offline',
      description: 'It will not connect.',
    );
    final ticketId = service.tickets.single.id;

    expect(service.uploadFailed, isTrue);
    expect(service.pendingSyncCount, 1);
    await service.syncPending();

    expect(service.uploadFailed, isFalse);
    expect(service.pendingSyncCount, 0);
    expect(uploads[0].single['clientTicketId'], ticketId);
    expect(uploads[1].single['clientTicketId'], ticketId);

    await service.resolveItem('support_tickets', ticketId);

    expect(uploads[2].single['clientTicketId'], ticketId);
    expect(uploads[2].single['status'], 'resolved');
    expect(service.tickets.single.remoteStatus, 'resolved');
    expect(service.pendingSyncCount, 0);
    service.dispose();
  });

  test('splits pending uploads at the backend batch limit', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'support_tickets': List<String>.generate(101, (index) {
        final id =
            '00000000-0000-4000-8000-${index.toString().padLeft(12, '0')}';
        return jsonEncode(SupportItem(
          id: id,
          title: 'Ticket $index',
          description: 'Offline submission.',
          createdAt: '2026-01-01T00:00:00.000Z',
          syncConsent: true,
        ).toMap());
      }),
    });
    final uploadedBatchSizes = <int>[];
    final service = SupportService(
      uploadBatch: (items) async {
        uploadedBatchSizes.add(items.length);
        return items.map((item) => item['clientTicketId']! as String).toSet();
      },
      canUpload: () => true,
    );

    await service.ready;
    await service.syncPending();

    expect(uploadedBatchSizes, <int>[100, 1]);
    expect(service.pendingSyncCount, 0);
    service.dispose();
  });
}
