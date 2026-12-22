import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/diag.dart';
import '../data/firebase_bootstrap.dart';
import '../data/pickup_models.dart';
import '../data/pickup_service.dart';

enum PickupBootState { booting, ready, failed }

class PickupController extends ChangeNotifier {
  PickupService? _service;
  bool _disposed = false;
  bool _started = false;

  PickupBootState bootState = PickupBootState.booting;
  String? bootError;

  // ── حالة شاشة التحقق ──────────────────────────────────────
  bool verifying = false;
  bool processing = false;
  PickupTicket? ticket;
  bool notFound = false;
  String? lookupError;
  String? actionError;
  String? codeError;
  PickupDone? done;

  // ── السجل المحلي (على هذا الجهاز فقط) ─────────────────────
  List<PickupHistoryEntry> history = <PickupHistoryEntry>[];
  bool historyLoaded = false;

  final List<DateTime> _failedAttempts = <DateTime>[];
  static const String _historyKey = 'pickup_history_v1';
  static const int _maxFailedAttempts = 15;
  static const Duration _attemptWindow = Duration(minutes: 5);
  static const int _historyLimit = 200;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // ── دورة الحياة ────────────────────────────────────────────

  Future<void> start() async {
    if (_started && bootState == PickupBootState.ready) return;
    _started = true;
    bootState = PickupBootState.booting;
    bootError = null;
    _notify();
    try {
      var ok = FirebaseBootstrap.ready;
      if (!ok) ok = await FirebaseBootstrap.init();
      if (_disposed) return;
      if (!ok) {
        bootState = PickupBootState.failed;
        bootError =
            'تعذر تهيئة الاتصال بالخدمة — تحقق من اتصالك بالإنترنت ثم أعد المحاولة';
        _notify();
        return;
      }
      final service = _service ??= PickupService();
      await service.ensureSession();
      if (_disposed) return;
      bootState = PickupBootState.ready;
      bootError = null;
      _notify();
      await _loadHistory();
    } catch (e) {
      if (_disposed) return;
      Diag.log('start failed: $e');
      bootState = PickupBootState.failed;
      bootError = _service?.friendlyError(e) ??
          'تعذر تهيئة الاتصال بالخدمة — تحقق من اتصالك بالإنترنت ثم أعد المحاولة';
      _notify();
    }
  }

  // ── السجل المحلي ───────────────────────────────────────────

  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_historyKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final list = <PickupHistoryEntry>[];
          for (final item in decoded) {
            final entry = PickupHistoryEntry.fromJson(asMap(item));
            if (entry != null) list.add(entry);
          }
          list.sort((a, b) => b.at.compareTo(a.at));
          history = list;
        }
      }
    } catch (e) {
      Diag.log('history load failed: $e');
    }
    historyLoaded = true;
    _notify();
  }

  Future<void> _saveHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = history.map((e) => e.toJson()).toList();
      await prefs.setString(_historyKey, jsonEncode(data));
    } catch (e) {
      Diag.log('history save failed: $e');
    }
  }

  Future<void> _addHistory(PickupHistoryEntry entry) async {
    history = <PickupHistoryEntry>[entry, ...history];
    if (history.length > _historyLimit) {
      history = history.sublist(0, _historyLimit);
    }
    await _saveHistory();
  }

  Future<void> removeHistory(String id) async {
    history = history.where((e) => e.id != id).toList();
    _notify();
    await _saveHistory();
  }

  Future<void> clearHistory() async {
    history = <PickupHistoryEntry>[];
    _notify();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_historyKey);
    } catch (e) {
      Diag.log('history clear failed: $e');
    }
  }

  List<PickupHistoryEntry> get todayEntries {
    final now = DateTime.now();
    final dayStart = DateTime(now.year, now.month, now.day);
    return history.where((e) => !e.at.isBefore(dayStart)).toList();
  }

  int get todayDelivered => todayEntries.where((e) => e.delivered).length;

  int get todayReturned => todayEntries.where((e) => e.returned).length;

  double get todayCodCollected => todayEntries
      .where((e) => e.delivered && e.isCod)
      .fold<double>(0, (sum, e) => sum + e.codAmount);

  // ── التحقق من الرمز ────────────────────────────────────────

  void resetVerify() {
    if (verifying || processing) return;
    ticket = null;
    notFound = false;
    lookupError = null;
    actionError = null;
    codeError = null;
    done = null;
    _notify();
  }

  Future<void> verify(String rawCode) async {
    if (verifying || processing) return;
    final code = rawCode.trim();
    final now = DateTime.now();
    actionError = null;
    done = null;

    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      codeError = 'أدخل رمزاً صحيحاً مكوّناً من 6 أرقام';
      notFound = false;
      lookupError = null;
      ticket = null;
      _notify();
      return;
    }

    _failedAttempts.removeWhere(
      (t) => now.difference(t) > _attemptWindow,
    );
    if (_failedAttempts.length >= _maxFailedAttempts) {
      codeError = 'تجاوزت عدد المحاولات الخاطئة — انتظر بضع دقائق ثم حاول مجدداً';
      _notify();
      return;
    }

    codeError = null;
    notFound = false;
    lookupError = null;
    ticket = null;
    verifying = true;
    _notify();

    final service = _service ??= PickupService();
    final res = await service.lookup(code);
    if (_disposed) return;

    verifying = false;
    if (res.ok) {
      _failedAttempts.clear();
      ticket = res.ticket;
    } else if (res.notFound) {
      _failedAttempts.add(now);
      notFound = true;
      lookupError = res.errorMessage ?? 'رمز غير صحيح — تأكد من الرمز مع العميل';
    } else {
      lookupError = res.errorMessage ?? 'تعذر الاتصال بالخدمة — حاول مرة أخرى';
    }
    _notify();
  }

  // ── تأكيد التسليم / الرفض ─────────────────────────────────

  Future<bool> confirmDelivery() async {
    final t = ticket;
    if (t == null || processing || t.used) return false;
    processing = true;
    actionError = null;
    _notify();

    final service = _service ??= PickupService();
    final res = await service.confirmDelivery(t);
    if (_disposed) return false;
    if (!res.ok) {
      processing = false;
      actionError = res.message;
      _notify();
      return false;
    }

    final at = DateTime.now();
    final entry = PickupHistoryEntry(
      id: '${at.microsecondsSinceEpoch}-${t.otp}',
      otp: t.otp,
      orderId: t.orderId,
      orderNumber: t.shortId,
      customerName: t.customerName,
      isCod: t.isCod,
      codAmount: t.isCod ? t.codAmount : 0,
      action: 'delivered',
      at: at,
    );
    await _addHistory(entry);
    if (_disposed) return false;

    done = PickupDone(
      action: 'delivered',
      ticket: t,
      at: at,
      partial: res.partial,
    );
    ticket = null;
    notFound = false;
    lookupError = null;
    actionError = null;
    processing = false;
    _notify();
    return true;
  }

  Future<bool> rejectDelivery(String reason) async {
    final t = ticket;
    if (t == null || processing || t.used) return false;
    processing = true;
    actionError = null;
    _notify();

    final cleanReason = reason.trim().isEmpty
        ? PickupService.defaultReturnReason
        : reason.trim();
    final service = _service ??= PickupService();
    final res = await service.rejectDelivery(t, cleanReason);
    if (_disposed) return false;
    if (!res.ok) {
      processing = false;
      actionError = res.message;
      _notify();
      return false;
    }

    final at = DateTime.now();
    final entry = PickupHistoryEntry(
      id: '${at.microsecondsSinceEpoch}-${t.otp}',
      otp: t.otp,
      orderId: t.orderId,
      orderNumber: t.shortId,
      customerName: t.customerName,
      isCod: t.isCod,
      codAmount: 0,
      action: 'returned',
      at: at,
    );
    await _addHistory(entry);
    if (_disposed) return false;

    done = PickupDone(
      action: 'returned',
      ticket: t,
      at: at,
      reason: cleanReason,
      partial: res.partial,
    );
    ticket = null;
    notFound = false;
    lookupError = null;
    actionError = null;
    processing = false;
    _notify();
    return true;
  }
}
