import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../core/diag.dart';
import '../core/format.dart';
import 'pickup_models.dart';

class PickupLookupResult {
  const PickupLookupResult({
    this.ticket,
    this.errorMessage,
    this.notFound = false,
  });

  final PickupTicket? ticket;
  final String? errorMessage;
  final bool notFound;

  bool get ok => ticket != null;
}

class PickupActionResult {
  const PickupActionResult({
    required this.ok,
    required this.message,
    this.partial = false,
  });

  final bool ok;
  final String message;

  /// نجحت العملية على الطلب لكن تعذّر تعليم وثيقة الرمز كمستخدمة.
  final bool partial;
}

/// الخدمة الأساسية لتطبيق نقطة الاستلام.
///
/// تعمل بجلسة Firebase Auth مجهولة (Anonymous) — نفس أسلوب صفحة
/// `pickup-verify.html` — لأن قواعد Firestore تسمح لأي مستخدم مسجّل:
///   - بقراءة `pickup_verifications/{otp}` (get فقط) عند إدخال الرمز.
///   - بتحديث `pickup_verifications/{otp}` بحقول used/action/usedAt فقط.
///   - بتحديث الطلب المرتبط عند تمرير `__pvOTP` صحيح غير مستخدم
///     وبالحقول المسموحة فقط (انظر firestore.rules).
class PickupService {
  PickupService();

  static const String defaultReturnReason =
      'العميل لم يحضر للاستلام من النقطة';

  static const List<String> returnReasonPresets = <String>[
    defaultReturnReason,
    'العميل رفض استلام الطلب',
    'المبلغ غير متوفر مع العميل',
  ];

  bool _sessionReady = false;

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// يضمن وجود جلسة Firebase Auth (جلسة مجهولة) قبل أي قراءة/كتابة.
  Future<void> ensureSession() async {
    if (_sessionReady) return;
    final auth = FirebaseAuth.instance;
    final existing = auth.currentUser;
    if (existing != null) {
      Diag.log('auth: using existing session uid=${existing.uid}');
      _sessionReady = true;
      return;
    }
    final cred = await auth.signInAnonymously();
    Diag.log('auth: anonymous session uid=${cred.user?.uid ?? '?'}');
    _sessionReady = true;
  }

  String friendlyError(Object e) {
    if (e is FirebaseException) {
      Diag.log('firebase error code=${e.code} message=${e.message}');
      switch (e.code) {
        case 'unavailable':
        case 'deadline-exceeded':
        case 'network-request-failed':
          return 'تعذر الاتصال بالإنترنت — تحقق من الاتصال ثم أعد المحاولة';
        case 'permission-denied':
          return 'تعذر تنفيذ العملية — ربما تم استخدام الرمز مسبقاً أو انتهت الجلسة. أعد التحقق من الرمز.';
        case 'not-found':
          return 'الطلب غير موجود في النظام';
        case 'failed-precondition':
          return 'الخدمة غير جاهزة حالياً — تأكد من الاتصال بالإنترنت وأعد المحاولة';
        case 'unauthenticated':
          _sessionReady = false;
          return 'تعذر التحقق من الجلسة — أعد المحاولة أو أعد تشغيل التطبيق';
        case 'operation-not-allowed':
        case 'admin-restricted-operation':
          return 'خدمة الدخول التلقائي غير مفعّلة — تواصل مع إدارة CHIZEN';
        default:
          return 'تعذر إكمال العملية — حاول مرة أخرى';
      }
    }
    Diag.log('error: $e');
    return 'تعذر إكمال العملية — حاول مرة أخرى';
  }

  Future<PickupLookupResult> lookup(String code) async {
    final otp = code.trim();
    try {
      await ensureSession();
      final snap =
          await _db.collection('pickup_verifications').doc(otp).get();
      if (!snap.exists) {
        Diag.log('lookup $otp: not found');
        return const PickupLookupResult(
          notFound: true,
          errorMessage: 'رمز غير صحيح — تأكد من الرمز مع العميل',
        );
      }
      final data = snap.data() ?? const <String, dynamic>{};
      final ticket = PickupTicket.fromDoc(otp, data);
      Diag.log(
        'lookup $otp: found order=${ticket.orderId} used=${ticket.used} '
        'pay=${ticket.paymentStatusRaw} items=${ticket.itemCount}',
      );
      return PickupLookupResult(ticket: ticket);
    } catch (e) {
      Diag.log('lookup $otp failed: $e');
      return PickupLookupResult(errorMessage: friendlyError(e));
    }
  }

  Future<bool> _markPickupUsed(String otp, String action) async {
    for (var attempt = 1; attempt <= 2; attempt++) {
      try {
        await _db
            .collection('pickup_verifications')
            .doc(otp)
            .update(<String, dynamic>{
          'used': true,
          'action': action,
          'usedAt': FieldValue.serverTimestamp(),
        });
        return true;
      } catch (e) {
        Diag.log('mark used ($action) $otp attempt $attempt failed: $e');
        if (attempt == 1) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
    }
    return false;
  }

  /// تأكيد استلام العميل للطلب من نقطة الاستلام.
  Future<PickupActionResult> confirmDelivery(PickupTicket ticket) async {
    final otp = ticket.otp.trim();
    try {
      await ensureSession();
      final now = FieldValue.serverTimestamp();
      final isCod = ticket.isCod;
      final amount = isCod ? ticket.codAmount : 0.0;

      // الحقول المسموحة في قاعدة الطلبات عند وجود __pvOTP صحيح غير مستخدم:
      // fulfillmentStage, workflowStatus, deliveredAt, codCollected, codAmount,
      // codCollectedAt, pickupPointDeliveryAt, receivedByCustomer, __pvOTP.
      final update = <String, dynamic>{
        'fulfillmentStage': 'delivered',
        'workflowStatus': 'delivered',
        'deliveredAt': now,
        'pickupPointDeliveryAt': now,
        'receivedByCustomer': true,
        '__pvOTP': otp,
      };
      if (isCod) {
        update['codCollected'] = true;
        update['codAmount'] = amount;
        update['codCollectedAt'] = now;
      }
      await _db.collection('orders').doc(ticket.orderId).update(update);
      Diag.log(
        'confirm $otp: order ${ticket.orderId} updated '
        '(cod=$isCod amount=$amount)',
      );
      final marked = await _markPickupUsed(otp, 'delivered');
      return PickupActionResult(
        ok: true,
        partial: !marked,
        message: isCod
            ? 'تم التسليم وتحصيل ${formatMoney(amount)}'
            : 'تم التسليم بنجاح',
      );
    } catch (e) {
      Diag.log('confirm $otp failed: $e');
      return PickupActionResult(ok: false, message: friendlyError(e));
    }
  }

  /// رفض الاستلام / إرجاع الطلب ليستلمه المندوب من النقطة.
  Future<PickupActionResult> rejectDelivery(
    PickupTicket ticket,
    String reason,
  ) async {
    final otp = ticket.otp.trim();
    final cleanReason =
        reason.trim().isEmpty ? defaultReturnReason : reason.trim();
    try {
      await ensureSession();
      await _db.collection('orders').doc(ticket.orderId).update(
        <String, dynamic>{
          'fulfillmentStage': 'return_pending',
          'workflowStatus': 'return_pending',
          'returnReason': cleanReason,
          'returnInitiatedAt': FieldValue.serverTimestamp(),
          'returnFromPickupPoint': true,
          '__pvOTP': otp,
        },
      );
      Diag.log('reject $otp: order ${ticket.orderId} -> return_pending');
      final marked = await _markPickupUsed(otp, 'returned');
      return PickupActionResult(
        ok: true,
        partial: !marked,
        message: 'تم تسجيل الرفض وإرجاع الطلب',
      );
    } catch (e) {
      Diag.log('reject $otp failed: $e');
      return PickupActionResult(ok: false, message: friendlyError(e));
    }
  }
}
