import 'package:nexera_erp/features/auth/view/login_view.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nexera_erp/app/nexera_app.dart';
import 'package:nexera_erp/core/model/entities.dart';
import 'package:nexera_erp/core/session/session_store.dart';
import 'package:nexera_erp/ui/billing_pages.dart';
import 'package:nexera_erp/ui/booking_pages.dart';
import 'package:nexera_erp/ui/cash_pages.dart';
import 'package:nexera_erp/ui/home_pages.dart';
import 'package:nexera_erp/ui/job_pages.dart';
import 'package:nexera_erp/ui/qc_pages.dart';
import 'package:nexera_erp/ui/repair_pages.dart';
import 'package:nexera_erp/ui/request_pages.dart';
import 'package:nexera_erp/ui/return_pages.dart';
import 'package:nexera_erp/ui/service_pages.dart';
import 'package:nexera_erp/ui/settings_pages.dart';

final out = Platform.environment['OUT'] ?? '';
final only = Platform.environment['ONLY'] ?? '';
final w = int.parse(Platform.environment['W'] ?? '390');
final h = int.parse(Platform.environment['H'] ?? '844');

final now = DateTime.now();
String iso(int d) => now.add(Duration(days: d)).toIso8601String();
const names = ['Priya Nair', 'Rahul Menon', 'Fathima Zahra', 'Joseph Mathew'];
const devs = ['Galaxy S23 Ultra', 'iPhone 14 Pro', 'ThinkPad X1 Carbon', 'OnePlus 11R'];
const comps = ['Display cracked', 'Battery drains fast', 'No power', 'Charging port loose'];
const stages = ['REPAIR', 'INCOMING', 'QC', 'RACK'];
Map<String, dynamic> row(int i) => {
  'id': 'i$i', 'itemId': 'i$i', 'entryId': 'e$i', 'serviceNo': 'SVC-10${42 + i}', 'entryNo': 'SVC-10${42 + i}',
  'returnNo': 'RET-00$i', 'originalServiceNo': 'SVC-09${12 + i}', 'billNo': 'SB-20${i + 1}', 'bookingNo': 'BK-30$i',
  'customerId': 'c$i', 'customerName': names[i % 4], 'fullName': names[i % 4], 'phone': '98470 1234$i', 'mobileNumber': '98470 1234$i', 'code': 'CUS-0$i',
  'customer': {'id': 'c$i', 'fullName': names[i % 4], 'mobileNumber': '98470 1234$i'},
  'branchId': 'b1', 'branchName': 'Main Branch', 'branch': {'id': 'b1', 'name': 'Main Branch'},
  'deviceLabel': devs[i % 4], 'deviceName': devs[i % 4], 'description': comps[i % 4], 'text': comps[i % 4], 'title': comps[i % 4],
  'deviceModelId': 'm$i', 'deviceModel': {'id': 'm$i', 'name': devs[i % 4], 'brand': 'Brand'}, 'serviceType': {'id': 't1', 'name': 'Mobile'}, 'serviceTypeId': 't1',
  'complaints': [ {'id': 'k1', 'text': comps[i % 4], 'resolved': i == 0, 'price': 850}, {'id': 'k2', 'text': 'Back glass loose', 'price': 300} ],
  'collectedItems': [ {'id': 'a1', 'name': 'Charger'}, {'id': 'a2', 'name': 'Back cover'} ],
  'stage': stages[i % 4], 'stageType': stages[i % 4], 'currentStage': {'id': 's', 'name': stages[i % 4], 'type': stages[i % 4]},
  'technicianId': 'u1', 'technicianName': i == 1 ? '' : 'Arun Kumar', 'estimatedReadyAt': iso(i == 3 ? -2 : i), 'entryDate': iso(-3), 'createdAt': iso(-i),
  'estimatedServiceAmount': 1200, 'estimatedSpareAmount': 3400,
  'productName': 'S23 Ultra Display', 'productId': 'p$i', 'quantity': 1, 'unitPrice': 2500, 'sellingPrice': 2500, 'availableStock': 4, 'requestedByName': 'Arun Kumar',
  'grandTotal': 4850, 'paidTotal': i == 0 ? 0 : (i == 1 ? 2000 : 4850), 'dueBalance': i == 0 ? 4850 : (i == 1 ? 2850 : 0), 'subtotal': 4110, 'taxTotal': 740, 'taxName': 'GST', 'taxRate': 18,
  'lines': [ {'id': 'l1', 'description': 'Display replacement', 'kind': 'SERVICE', 'unitPrice': 1200, 'lineTotal': 1416, 'taxAmount': 216, 'taxableAmount': 1200, 'deviceLabel': devs[i % 4]}, {'id': 'l2', 'description': 'S23 Ultra Display', 'kind': 'SPARE', 'unitPrice': 2910, 'lineTotal': 3434, 'taxAmount': 524, 'taxableAmount': 2910, 'deviceLabel': devs[i % 4]} ],
  'priority': i == 0 ? 'HIGH' : 'MEDIUM', 'preferredDate': '2027-01-0${i + 2}', 'timeSlot': '10:00 - 12:00',
  'notes': 'Handle with care', 'message': '${devs[i % 4]} moved to repair', 'readAt': i < 2 ? null : iso(-1),
  'isActive': true, 'capacity': 12, 'used': 3 + i, 'free': 9 - i, 'shelves': ['A1', 'A2', 'A3'],
};
List rows([int n = 4]) => [for (var i = 0; i < n; i++) row(i)];
Map<String, dynamic> named(String id, String n) => {...row(0), 'id': id, 'name': n, 'label': n};

class Client extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest r) async {
    final p = r.url.path;
    Object data;
    final f = r.url.queryParameters['filter'];
    if (p.endsWith('/auth/me')) {
      data = {'id': 'u1', 'firstName': 'Arun', 'lastName': 'Kumar', 'email': 'arun@example.com', 'phone': '98470 55555', 'employeeCode': 'EMP-014', 'role': 'Technician', 'permissions': ['all:manage', 'service.entry.create']};
    } else if (p.endsWith('/health/live')) { data = {'status': 'ok'};
    } else if (p.contains('unread-count')) { data = {'count': 3};
    } else if (p.endsWith('/branches')) { data = [ {'id': 'b1', 'name': 'Main Branch', 'code': 'MAIN'}, {'id': 'b2', 'name': 'Kochi', 'code': 'KOC'} ];
    } else if (p.contains('work-queue')) {
      final n = {'INCOMING': [1], 'ACTIVE': [0, 1, 2, 3], 'DUE_TODAY': [0], 'WAITING_SPARE': [2], 'OVERDUE': [3], 'COMPLETED': <int>[]}[f] ?? [0];
      data = {'rows': [for (final i in n) row(i)]};
    } else if (p.endsWith('/activity')) { data = [ for (var i = 0; i < 3; i++) {'id': 'x$i', 'title': 'Stage changed', 'action': 'STAGE', 'description': 'Moved to repair', 'actorName': 'Arun Kumar', 'createdAt': iso(-i)} ];
    } else if (p.endsWith('/flow')) { data = {'stages': [ for (final (i, s) in ['Service entry', 'Assign technician', 'Repair', 'Quality check', 'Rack', 'Collect & bill'].indexed) {'id': 's$i', 'name': s, 'type': ['INTAKE','ASSIGN','WORK','QC','RACK','DELIVERY'][i], 'order': i, 'sortOrder': i, 'isActive': true} ], 'transitions': []};
    } else if (p.endsWith('/actions')) { data = {'stages': [], 'actions': []};
    } else if (p.contains('number-config')) { data = {'prefix': 'SVC', 'sequenceStart': 1042, 'padding': 4};
    } else if (p.contains('config')) { data = {};
    } else if (p.endsWith('/service/types')) { data = [named('t1', 'Mobile'), named('t2', 'Laptop')];
    } else if (p.contains('/complaints') || p.contains('qc-criteria')) { data = [named('k1', 'Display check'), named('k2', 'Battery health'), named('k3', 'Speaker test')];
    } else if (p.contains('custom-fields')) { data = [];
    } else if (p.contains('collected-items')) { data = [named('a1', 'Charger'), named('a2', 'Back cover')];
    } else if (p.contains('brands')) { data = [named('b', 'Samsung'), named('b2', 'Apple')];
    } else if (p.contains('technicians') || p.endsWith('/users')) { data = [named('u1', 'Arun Kumar'), named('u2', 'Meera S')];
    } else if (p.contains('racks')) { data = [named('r1', 'Rack A'), named('r2', 'Rack B')];
    } else if (p.contains('payment-methods')) { data = [named('p1', 'Cash'), named('p2', 'UPI')];
    } else if (p.contains('warehouses')) { data = [named('w1', 'Main Warehouse')];
    } else if (p.contains('device-models')) { data = [for (var i = 0; i < 4; i++) named('m$i', devs[i])];
    } else if (p.contains('/service/items/')) { data = {...row(0), 'item': row(0), 'entry': row(0)};
    } else if (p.contains('/advances')) { data = {'rows': [], 'total': 0};
    } else if (p.contains('/entries/e') || p.contains('/bills/i') || p.contains('/bookings/i')) {
      data = {...row(0), 'items': p.contains('/entries/') ? [row(0), row(1)] : row(0)['lines']};
    } else { data = rows(); }
    final b = utf8.encode(jsonEncode({'success': true, 'data': data, 'meta': {'pagination': {'total': 4}}}));
    return http.StreamedResponse(Stream.value(b), 200, headers: {'content-type': 'application/json; charset=utf-8'});
  }
}

TechJob job(int i) => TechJob(id: 'i$i', entryId: 'e$i', code: 'SVC-10${42 + i}', device: devs[i], customer: names[i], complaint: comps[i], stage: ['Repair', 'Incoming', 'Quality Check', 'Ready / Rack'][i], ready: 'Today, 5:00 PM', branch: 'Main Branch', buckets: {'Active'});

final pages = <String, Widget Function()>{
  'service': () => const ServiceEntriesPage(), 'billing': () => const ServiceBillsPage(), 'more': () => const MorePage(),
  'expired2': () => const LoginView(notice: 'x', domain: 'nexcrest'), 'mywork': () => const MyWorkPage(), 'notif': () => const NotificationsPage(), 'profile': () => const ProfilePage(),
  'jobs': () => const MyJobsPage(), 'jobdetail': () => JobDetailsPage(job: job(0)), 'incoming': () => IncomingAssignmentPage(job: job(1)),
  'assign': () => const AssignTechnicianPage(entryId: 'e0', serviceNo: 'SVC-1042'), 'transfer': () => TransferDevicePage(deviceId: 'i0', title: devs[0], technician: 'Arun Kumar'), 'workflow': () => const ServiceWorkflowPage(),
  'overview': () => const EntryOverviewPage(entryId: 'e0', code: 'SVC-1042'), 'newentry': () => const NewEntryPage(), 'adddevice': () => const AddDevicePage(branchId: 'b1', branchName: 'Main Branch', customerId: 'c0', customerName: 'Priya Nair'),
  'review': () => const ReviewEntryPage(serviceAmount: 1200, partsAmount: 3400, branchName: 'Main Branch', customerName: 'Priya Nair'), 'selcust': () => const SelectCustomerPage(), 'newcust': () => const CreateCustomerPage(), 'cancel': () => const CancelEntryPage(), 'print': () => const EntryPrintPage(entryId: 'e0', code: 'SVC-1042'),
  'repair': () => RepairPage(deviceId: 'i0', title: devs[0], technician: 'Arun Kumar'), 'notes': () => const RepairNotesPage(), 'parts': () => PartsChargesPage(deviceId: 'i0', title: devs[0]), 'outcome': () => RepairOutcomePage(deviceId: 'i0', title: devs[0]), 'cannot': () => CannotRepairPage(deviceId: 'i0', title: devs[0], complaint: comps[0]),
  'qc': () => const QualityCheckPage(), 'qccheck': () => QcChecklistPage(deviceId: 'i0', title: devs[0], subtitle: names[0]), 'qchist': () => const QcHistoryPage(), 'rack': () => const ReadyRackPage(), 'alloc': () => AllocateRackPage(deviceId: 'i0', branchId: 'b1', label: devs[0], customer: names[0], serviceNo: 'SVC-1042'),
  'requests': () => const RequestsPage(), 'reqcomp': () => RequestComplaintPage(deviceId: 'i0', title: devs[0]), 'spares': () => const SparePartsPage(), 'reqpart': () => RequestPartPage(deviceId: 'i0', title: devs[0]), 'fulfil': () => const FulfilStockPage(), 'purchase': () => const PurchaseRequestPage(), 'fulpur': () => const FulfilPurchasePage(), 'retunused': () => const ReturnUnusedPage(), 'buy': () => const BuySparePage(requests: []),
  'returns': () => const ServiceReturnsPage(), 'newreturn': () => const NewReturnPage(), 'warranty': () => WarrantyPage(deviceId: 'i0', entryId: 'e0', serviceNo: 'SVC-1042', title: devs[0]),
  'bookings': () => const ServiceBookingsPage(), 'booking': () => const BookingDetailPage(bookingId: 'i0'), 'newbooking': () => const NewBookingPage(),
  'createbill': () => const CreateBillPage(), 'editcharges': () => const EditChargesPage(), 'billprev': () => const BillPreviewPage(customerId: 'c0', branchId: 'b1', customerName: 'Priya Nair', branchName: 'Main Branch'), 'entrybill': () => const EntryBillingPage(entryId: 'e0'), 'billdetail': () => const BillDetailPage(billId: 'i0', code: 'SB-201'),
  'cash': () => const CashCollectionPage(), 'cashhist': () => const CollectionHistoryPage(), 'collect': () => const CollectCashPage(billId: 'i0', code: 'SB-201', customer: 'Priya Nair', total: 4850, outstanding: 4850), 'receipt': () => const CashReceiptPage(amount: 2000, remaining: 2850, code: 'SB-201', customer: 'Priya Nair', billId: 'i0'), 'handover': () => CollectBillHandoverPage(deviceId: 'i0', entryId: 'e0', serviceNo: 'SVC-1042', title: devs[0], customer: names[0]),
  'config': () => const ServiceConfigPage(), 'defflow': () => const DefaultWorkflowPage(), 'models': () => const DeviceModelsPage(), 'types': () => const DeviceTypesPage(), 'pricing': () => const ServicePricingPage(), 'racks': () => const RacksPage(), 'numbering': () => const NumberingPage(), 'sticker': () => const StickerPage(), 'posting': () => const BillingPostingPage(),
};

void main() {
  setUpAll(() async {
    final m = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final f in m) {
      final l = FontLoader(f['family']);
      for (final a in f['fonts']) { l.addFont(rootBundle.load(a['asset'])); }
      await l.load();
    }
  });
  Future<void> shot(WidgetTester t, String name) async {
    final b = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    await t.runAsync(() async {
      final img = await b.toImage(pixelRatio: 1.5);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$out/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  }
  Future<void> settle(WidgetTester t) async { for (var i = 0; i < 12; i++) { await t.pump(const Duration(milliseconds: 100)); } }
  final sel = only.isEmpty ? null : only.split(',').toSet();
  for (final name in ['domain', 'login', 'expired', 'home', ...pages.keys]) {
    if (sel != null && !sel.contains(name)) continue;
    testWidgets(name, (t) async {
      SystemChannels.platform; 
      debugDisableShadows = false;
      t.view.physicalSize = Size(w.toDouble(), h.toDouble()); t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final errs = <String>[]; final old = FlutterError.onError;
      FlutterError.onError = (d) => errs.add(d.exceptionAsString().split('\n').first);
      final st = MemorySessionStore();
      if (name != 'domain') st.domain = 'nexcrest';
      if (name != 'domain' && name != 'login') st.token = 'tok';
      await t.pumpWidget(RepaintBoundary(key: const ValueKey('shot'), child: buildApp(httpClient: Client(), sessionStore: st)));
      await settle(t);
      if (pages[name] != null) {
        final nav = t.state<NavigatorState>(find.byType(Navigator).first);
        nav.push(MaterialPageRoute<void>(builder: (_) => pages[name]!()));
        await settle(t);
      }
      if (Platform.environment['SCROLL'] != null) { await t.drag(find.byType(ListView).first, const Offset(0, -700)); await settle(t); }
      await settle(t);
      await shot(t, name);
      FlutterError.onError = old; debugDisableShadows = true;
      for (final e in errs.toSet()) { print('ISSUE $name: $e'); }
      await t.pumpWidget(const SizedBox()); await t.pump(const Duration(seconds: 5));
    });
  }
}
