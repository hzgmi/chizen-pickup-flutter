import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/format.dart';

// ───────────────────────── helpers ─────────────────────────

String asString(dynamic v) {
  if (v == null) return '';
  if (v is String) return v;
  return v.toString();
}

double asDouble(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim()) ?? 0;
  return 0;
}

int asInt(dynamic v) => asDouble(v).round();

bool asBool(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final s = v.trim().toLowerCase();
    return s == 'true' || s == '1' || s == 'yes';
  }
  return false;
}

Map<String, dynamic> asMap(dynamic v) {
  if (v is Map) {
    return v.map((k, val) => MapEntry(k.toString(), val));
  }
  return const <String, dynamic>{};
}

List<dynamic> asList(dynamic v) => v is List ? v : const <dynamic>[];

DateTime? asDate(dynamic v) {
  if (v == null) return null;
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  if (v is String) return DateTime.tryParse(v);
  if (v is Map) {
    final sec = v['seconds'] ?? v['_seconds'];
    if (sec is num) {
      final nanos = v['nanoseconds'] ?? v['_nanoseconds'];
      final extraMs = nanos is num ? (nanos / 1000000).round() : 0;
      return DateTime.fromMillisecondsSinceEpoch(sec.toInt() * 1000 + extraMs);
    }
  }
  return null;
}

// ───────────────────────── items ─────────────────────────

class PickupItem {
  const PickupItem({
    required this.name,
    required this.variant,
    required this.qty,
    required this.price,
  });

  final String name;
  final String variant;
  final int qty;
  final double price;

  double get subtotal => price * qty;

  factory PickupItem.fromRaw(dynamic raw, {int fallbackIndex = 0}) {
    final m = asMap(raw);
    final rawQty = asDouble(m['qty'] ?? m['quantity'] ?? 1);
    final qty = rawQty <= 0 ? 1 : rawQty.round();
    var name = asString(m['name'] ?? m['title'] ?? m['productName']).trim();
    if (name.isEmpty) name = 'منتج ${fallbackIndex + 1}';
    final variantParts = <String>[];
    for (final key in const ['color', 'size', 'storage', 'ram', 'weight', 'variant']) {
      final v = asString(m[key]).trim();
      if (v.isNotEmpty && !variantParts.contains(v)) variantParts.add(v);
    }
    return PickupItem(
      name: name,
      variant: variantParts.join(' · '),
      qty: qty,
      price: asDouble(m['price']),
    );
  }
}

// ───────────────────────── ticket ─────────────────────────

enum PickupPayment { paid, cod, unknown }

/// لقطة الطلب المخزّنة في `pickup_verifications/{otp}`.
class PickupTicket {
  const PickupTicket({
    required this.otp,
    required this.orderId,
    required this.orderNumber,
    required this.customerName,
    required this.customerPhone,
    required this.items,
    required this.total,
    required this.amountToCollect,
    required this.paymentStatusRaw,
    required this.pickupPointName,
    required this.deliveryMgrName,
    required this.deliveryMgrPhone,
    required this.used,
    required this.action,
    required this.usedAt,
    required this.createdAt,
  });

  final String otp;
  final String orderId;
  final String orderNumber;
  final String customerName;
  final String customerPhone;
  final List<PickupItem> items;
  final double total;
  final double amountToCollect;
  final String paymentStatusRaw;
  final String pickupPointName;
  final String deliveryMgrName;
  final String deliveryMgrPhone;
  final bool used;
  final String action;
  final DateTime? usedAt;
  final DateTime? createdAt;

  PickupPayment get payment {
    final s = paymentStatusRaw.trim().toLowerCase();
    if (s == 'paid' || s == 'verified') return PickupPayment.paid;
    if (s == 'cod' || s == 'unpaid' || s == 'pending') return PickupPayment.cod;
    return PickupPayment.unknown;
  }

  bool get isPaid => payment == PickupPayment.paid;
  bool get isCod => payment == PickupPayment.cod;
  bool get isUnknownPayment => payment == PickupPayment.unknown;

  /// المبلغ المطلوب تحصيله من العميل — يُعرض فقط عند الدفع عند الاستلام.
  double get codAmount {
    if (!isCod) return 0;
    if (amountToCollect > 0) return amountToCollect;
    return total;
  }

  int get itemCount => items.fold<int>(0, (sum, it) => sum + it.qty);
  int get lineCount => items.length;

  /// رقم الطلب المختصر الظاهر (#ABC123).
  String get shortId {
    final n = orderNumber.trim();
    if (n.isNotEmpty) return n;
    return shortOrderId(orderId);
  }

  bool get wasDelivered => action.trim().toLowerCase() == 'delivered';
  bool get wasReturned => action.trim().toLowerCase() == 'returned';

  factory PickupTicket.fromDoc(String otp, Map<String, dynamic> data) {
    final items = <PickupItem>[];
    final rawItems = asList(data['items']);
    if (rawItems.isNotEmpty) {
      for (final raw in rawItems) {
        items.add(PickupItem.fromRaw(raw, fallbackIndex: items.length));
      }
    } else {
      // توافق: بعض الوثائق القديمة تحفظ العناصر ضمن categories[k].items.
      final cats = asMap(data['categories']);
      for (final cat in cats.values) {
        final catItems = asList(asMap(cat)['items']);
        for (final raw in catItems) {
          items.add(PickupItem.fromRaw(raw, fallbackIndex: items.length));
        }
      }
    }
    final orderId = asString(data['orderId']).trim();
    final rawName = asString(data['customerName'] ?? data['name']).trim();
    return PickupTicket(
      otp: otp.trim(),
      orderId: orderId,
      orderNumber: asString(data['orderNumber']).trim(),
      customerName: rawName.isEmpty ? 'عميل' : rawName,
      customerPhone: asString(data['customerPhone'] ?? data['phone']).trim(),
      items: items,
      total: asDouble(data['total']),
      amountToCollect: asDouble(data['amountToCollect']),
      paymentStatusRaw: asString(data['paymentStatus']).trim(),
      pickupPointName: asString(data['pickupPointName']).trim(),
      deliveryMgrName: asString(data['deliveryMgrName']).trim(),
      deliveryMgrPhone: asString(data['deliveryMgrPhone']).trim(),
      used: asBool(data['used']),
      action: asString(data['action']).trim(),
      usedAt: asDate(data['usedAt']),
      createdAt: asDate(data['createdAt']),
    );
  }
}

// ───────────────────────── result after action ─────────────────────────

class PickupDone {
  const PickupDone({
    required this.action,
    required this.ticket,
    required this.at,
    this.reason = '',
    this.partial = false,
  });

  /// `delivered` أو `returned`.
  final String action;
  final PickupTicket ticket;
  final DateTime at;
  final String reason;

  /// تم تحديث الطلب لكن تعذّر تعليم الرمز كمستخدم (تحذير فقط).
  final bool partial;

  bool get delivered => action == 'delivered';
  bool get returned => action == 'returned';
}

// ───────────────────────── local history ─────────────────────────

class PickupHistoryEntry {
  const PickupHistoryEntry({
    required this.id,
    required this.otp,
    required this.orderId,
    required this.orderNumber,
    required this.customerName,
    required this.isCod,
    required this.codAmount,
    required this.action,
    required this.at,
  });

  final String id;
  final String otp;
  final String orderId;
  final String orderNumber;
  final String customerName;
  final bool isCod;
  final double codAmount;

  /// `delivered` أو `returned`.
  final String action;
  final DateTime at;

  bool get delivered => action == 'delivered';
  bool get returned => action == 'returned';

  String get displayOrderNumber {
    final n = orderNumber.trim();
    if (n.isNotEmpty) return n;
    return shortOrderId(orderId);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'otp': otp,
        'orderId': orderId,
        'orderNumber': orderNumber,
        'customerName': customerName,
        'isCod': isCod,
        'codAmount': codAmount,
        'action': action,
        'at': at.toIso8601String(),
      };

  static PickupHistoryEntry? fromJson(Map<String, dynamic> m) {
    final at = DateTime.tryParse(asString(m['at']).trim());
    if (at == null) return null;
    final action = asString(m['action']).trim();
    if (action != 'delivered' && action != 'returned') return null;
    final id = asString(m['id']).trim();
    final orderId = asString(m['orderId']).trim();
    if (id.isEmpty && orderId.isEmpty) return null;
    final rawName = asString(m['customerName']).trim();
    return PickupHistoryEntry(
      id: id.isEmpty ? '${at.microsecondsSinceEpoch}-$orderId' : id,
      otp: asString(m['otp']).trim(),
      orderId: orderId,
      orderNumber: asString(m['orderNumber']).trim(),
      customerName: rawName.isEmpty ? 'عميل' : rawName,
      isCod: asBool(m['isCod']),
      codAmount: asDouble(m['codAmount']),
      action: action,
      at: at,
    );
  }
}
