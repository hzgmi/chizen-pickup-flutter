import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/pickup_models.dart';
import '../../data/pickup_service.dart';
import '../../state/pickup_controller.dart';
import '../../widgets/common.dart';

class VerifyView extends StatefulWidget {
  const VerifyView({super.key, required this.controller});

  final PickupController controller;

  @override
  State<VerifyView> createState() => _VerifyViewState();
}

class _VerifyViewState extends State<VerifyView> {
  final TextEditingController _otpCtrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _otpCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final c = widget.controller;
    if (c.verifying || c.processing) return;
    FocusScope.of(context).unfocus();
    await c.verify(_otpCtrl.text);
    if (!mounted) return;
    if (c.ticket != null) {
      _otpCtrl.clear();
      FocusScope.of(context).unfocus();
    } else if (c.notFound) {
      _otpCtrl.clear();
      _focusNode.requestFocus();
    } else if (c.codeError != null || c.lookupError != null) {
      _focusNode.requestFocus();
    }
  }

  void _startNew() {
    final c = widget.controller;
    c.resetVerify();
    _otpCtrl.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  Future<void> _confirm(PickupTicket t) async {
    final c = widget.controller;
    final lines = <String>[
      'رقم الطلب: #${t.shortId}',
      'العميل: ${t.customerName}',
    ];
    if (t.isCod) {
      lines.add(
        'سيتم تسجيل تحصيل ${formatMoney(t.codAmount)} نقداً من العميل.',
      );
    } else if (t.isPaid) {
      lines.add('الطلب مدفوع مسبقاً — لا يُطلب أي مبلغ من العميل.');
    } else {
      lines.add('حالة الدفع غير محددة — لن يُسجَّل أي مبلغ.');
    }
    lines.add('لا يمكن التراجع عن التأكيد.');
    final ok = await showConfirmDialog(
      context,
      title: 'تأكيد تسليم الطلب؟',
      message: lines.join('\n'),
      confirmLabel: t.isCod ? 'تأكيد التسليم والتحصيل' : 'تأكيد التسليم',
    );
    if (!ok || !mounted) return;
    final success = await c.confirmDelivery();
    if (!mounted) return;
    if (!success) {
      showChzSnack(
        context,
        c.actionError ?? 'تعذر تأكيد التسليم',
        error: true,
      );
    }
  }

  Future<void> _reject(PickupTicket t) async {
    final c = widget.controller;
    final reason = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (_) => _RejectDialog(ticket: t),
    );
    if (reason == null || !mounted) return;
    final success = await c.rejectDelivery(reason);
    if (!mounted) return;
    if (!success) {
      showChzSnack(
        context,
        c.actionError ?? 'تعذر تسجيل الرفض',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final done = c.done;
    final t = c.ticket;

    Widget body;
    if (done != null) {
      body = _DoneCard(done: done, onNew: _startNew);
    } else if (t != null) {
      if (t.used) {
        body = _UsedCard(ticket: t, onNew: _startNew);
      } else {
        body = _TicketCard(
          ticket: t,
          controller: c,
          onConfirm: () => _confirm(t),
          onReject: () => _reject(t),
          onCancel: _startNew,
        );
      }
    } else {
      body = _buildEntry(c);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: body,
        ),
      ),
    );
  }

  Widget _buildEntry(PickupController c) {
    final errorText = c.codeError ?? c.lookupError;
    final busy = c.verifying || c.processing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChzCard(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 68,
                  height: 68,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: ChzColors.brandGradient,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: ChzColors.purple.withValues(alpha: 0.45),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.qr_code_scanner_rounded,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'أدخل رمز التسليم',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'اطلب من العميل الرمز المكوّن من 6 أرقام — يظهر في إشعار «طلبك في الطريق»',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ChzColors.violetSoft,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _otpCtrl,
                focusNode: _focusNode,
                enabled: !busy,
                autofocus: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                onSubmitted: (_) => _submit(),
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 10,
                  height: 1.25,
                ),
                cursorColor: ChzColors.violet,
                decoration: InputDecoration(
                  hintText: '------',
                  hintStyle: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: ChzColors.violet.withValues(alpha: 0.35),
                    letterSpacing: 10,
                    height: 1.25,
                  ),
                  filled: true,
                  fillColor: const Color(0xB30A0825),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 18,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: ChzColors.border,
                      width: 1.4,
                    ),
                  ),
                  disabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: ChzColors.borderSoft,
                      width: 1.2,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: ChzColors.purple,
                      width: 2,
                    ),
                  ),
                ),
              ),
              if (errorText != null) ...[
                const SizedBox(height: 12),
                InlineError(text: errorText),
              ],
              const SizedBox(height: 14),
              GradientButton(
                label: busy ? 'جارٍ التحقق من الرمز...' : 'تحقق من الرمز',
                icon: Icons.search_rounded,
                gradient: ChzColors.brandGradient,
                expand: true,
                busy: busy,
                fontSize: 15,
                padding: const EdgeInsets.symmetric(vertical: 15),
                onPressed: busy ? null : _submit,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: const [
            _HintChip(icon: '🔐', text: 'رمز من 6 أرقام'),
            _HintChip(icon: '💰', text: 'المبلغ يظهر فقط للدفع عند الاستلام'),
            _HintChip(icon: '⚡', text: 'تأكيد التسليم أو الرفض فوراً'),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'لا تشارك رمز التسليم مع أي شخص آخر',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0x99C4B5FD),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── entry helpers ─────────────────────────

class _HintChip extends StatelessWidget {
  const _HintChip({required this.icon, required this.text});

  final String icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x149B4DFF),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ChzColors.borderSoft),
      ),
      child: Text(
        '$icon $text',
        style: const TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: ChzColors.violetSoft,
        ),
      ),
    );
  }
}

// ───────────────────────── ticket card ─────────────────────────

class _TicketCard extends StatelessWidget {
  const _TicketCard({
    required this.ticket,
    required this.controller,
    required this.onConfirm,
    required this.onReject,
    required this.onCancel,
  });

  final PickupTicket ticket;
  final PickupController controller;
  final VoidCallback onConfirm;
  final VoidCallback onReject;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    final busy = controller.processing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PaymentBanner(ticket: t),
        const SizedBox(height: 12),
        ChzCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.receipt_long_rounded,
                    color: ChzColors.violet,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'بيانات الطلب',
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  ToneBadge(
                    label: 'طلب #${t.shortId}',
                    tone: 'violet',
                    fontSize: 11,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _InfoRow(icon: '👤', label: 'العميل', value: t.customerName),
              const SizedBox(height: 9),
              _InfoRow(icon: '📋', label: 'رقم الطلب', value: '#${t.shortId}'),
              if (t.pickupPointName.trim().isNotEmpty) ...[
                const SizedBox(height: 9),
                _InfoRow(
                  icon: '📍',
                  label: 'نقطة الاستلام',
                  value: t.pickupPointName.trim(),
                ),
              ],
              if (t.deliveryMgrName.trim().isNotEmpty) ...[
                const SizedBox(height: 9),
                _InfoRow(
                  icon: '🚚',
                  label: 'المندوب',
                  value: t.deliveryMgrName.trim(),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        ChzCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.inventory_2_rounded,
                    color: ChzColors.violet,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'المنتجات',
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  ToneBadge(
                    label: '${t.lineCount} صنف',
                    tone: 'violet',
                    fontSize: 10.5,
                  ),
                  const SizedBox(width: 6),
                  ToneBadge(
                    label: '${t.itemCount} قطعة',
                    tone: 'teal',
                    fontSize: 10.5,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (t.items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'لا توجد تفاصيل منتجات مسجلة لهذا الطلب',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: ChzColors.violet,
                    ),
                  ),
                )
              else
                for (var i = 0; i < t.items.length; i++) ...[
                  if (i > 0)
                    const Divider(color: Color(0x1FFFFFFF), height: 1),
                  _ItemRow(item: t.items[i], index: i + 1),
                ],
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x149B4DFF),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ChzColors.borderSoft),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'إجمالي عدد القطع',
                        style: TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: ChzColors.violet,
                        ),
                      ),
                    ),
                    Text(
                      '${t.itemCount}',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (controller.actionError != null) ...[
          InlineError(text: controller.actionError!),
        ],
        GradientButton(
          label: t.isCod
              ? 'تأكيد التسليم وتحصيل المبلغ'
              : 'تأكيد التسليم للعميل',
          icon: Icons.check_circle_rounded,
          gradient: ChzColors.greenGradient,
          expand: true,
          busy: busy,
          fontSize: 15,
          padding: const EdgeInsets.symmetric(vertical: 16),
          onPressed: busy ? null : onConfirm,
        ),
        const SizedBox(height: 10),
        _RedOutlineButton(
          label: 'رفض الاستلام / إرجاع الطلب',
          icon: Icons.undo_rounded,
          onTap: busy ? null : onReject,
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: busy ? null : onCancel,
          icon: const Icon(Icons.close_rounded, size: 16, color: ChzColors.violet),
          label: const Text(
            'إلغاء والتحقق من رمز آخر',
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: ChzColors.violet,
            ),
          ),
        ),
      ],
    );
  }
}

class _PaymentBanner extends StatelessWidget {
  const _PaymentBanner({required this.ticket});

  final PickupTicket ticket;

  @override
  Widget build(BuildContext context) {
    if (ticket.isCod) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 15),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF3B2508), Color(0xFF241608)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x99F59E0B), width: 1.4),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Text('💰', style: TextStyle(fontSize: 18)),
                SizedBox(width: 6),
                Text(
                  'الدفع عند الاستلام',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: ChzColors.amberLight,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'المبلغ المطلوب تحصيله من العميل',
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFFFCD34D),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatMoney(ticket.codAmount),
                style: const TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  color: ChzColors.goldLight,
                  height: 1.15,
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'حصّل المبلغ نقداً ثم أكّد التسليم',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: Color(0xCCFCD34D),
              ),
            ),
          ],
        ),
      );
    }

    if (ticket.isPaid) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF0B2E22), Color(0xFF071C15)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x9922C55E), width: 1.4),
        ),
        child: Column(
          children: const [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('✅', style: TextStyle(fontSize: 18)),
                SizedBox(width: 6),
                Text(
                  'مدفوع مسبقاً',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: ChzColors.greenLight,
                  ),
                ),
              ],
            ),
            SizedBox(height: 8),
            Text(
              'تم دفع قيمة الطلب مسبقاً — لا تطلب أي مبلغ من العميل',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xB34ADE80),
                height: 1.6,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF2A2440), Color(0xFF191531)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x9994A3B8), width: 1.4),
      ),
      child: Column(
        children: const [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('❓', style: TextStyle(fontSize: 18)),
              SizedBox(width: 6),
              Text(
                'حالة الدفع غير محددة',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFCBD5E1),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            'تأكد من المندوب قبل التسليم — لن يُطلب مبلغ تلقائياً',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFFCBD5E1),
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final String icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$icon $label',
          style: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: ChzColors.violet,
            height: 1.5,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.index});

  final PickupItem item;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: ChzColors.brandGradient,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              '$index',
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.4,
                  ),
                ),
                if (item.variant.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      item.variant,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: ChzColors.violetSoft,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0x1F9B4DFF),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: ChzColors.borderSoft),
            ),
            child: Text(
              '×${item.qty}',
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: ChzColors.violetSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RedOutlineButton extends StatelessWidget {
  const _RedOutlineButton({
    required this.label,
    required this.icon,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            color: const Color(0x1FEF4444),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x99EF4444), width: 1.4),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: ChzColors.redLight, size: 19),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFFCA5A5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── done card ─────────────────────────

class _DoneCard extends StatelessWidget {
  const _DoneCard({required this.done, required this.onNew});

  final PickupDone done;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final t = done.ticket;
    final delivered = done.delivered;
    return ChzCard(
      padding: const EdgeInsets.all(20),
      borderColor: delivered
          ? const Color(0x6622C55E)
          : const Color(0x66F59E0B),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient:
                    delivered ? ChzColors.greenGradient : ChzColors.amberGradient,
                boxShadow: [
                  BoxShadow(
                    color: (delivered ? ChzColors.green : ChzColors.amber)
                        .withValues(alpha: 0.4),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Icon(
                delivered ? Icons.check_rounded : Icons.undo_rounded,
                color: Colors.white,
                size: 44,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            delivered ? 'تم التسليم بنجاح' : 'تم تسجيل الرفض والإرجاع',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            delivered
                ? 'تم تحديث حالة الطلب إلى «تم التسليم».'
                : 'سيتم إعلام المندوب لاستلام البضاعة من النقطة.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: ChzColors.violetSoft,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0x149B4DFF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ChzColors.borderSoft),
            ),
            child: Column(
              children: [
                _InfoRow(
                  icon: '📋',
                  label: 'رقم الطلب',
                  value: '#${t.shortId}',
                ),
                const SizedBox(height: 8),
                _InfoRow(icon: '👤', label: 'العميل', value: t.customerName),
                const SizedBox(height: 8),
                _InfoRow(
                  icon: '🛒',
                  label: 'عدد القطع',
                  value: '${t.itemCount}',
                ),
              ],
            ),
          ),
          if (delivered && t.isCod) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0x26F59E0B),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x66F59E0B)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('💰', style: TextStyle(fontSize: 17)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'تم تحصيل ${formatMoney(t.codAmount)} نقداً',
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: ChzColors.goldLight,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (delivered && t.isPaid) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0x1F22C55E),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x5522C55E)),
              ),
              child: const Text(
                'الطلب مدفوع مسبقاً — لم يُطلب أي مبلغ من العميل',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: ChzColors.greenLight,
                  height: 1.5,
                ),
              ),
            ),
          ],
          if (delivered && t.isUnknownPayment) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0x1FF59E0B),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x55F59E0B)),
              ),
              child: const Text(
                'حالة الدفع غير محددة — لم يُسجَّل أي مبلغ',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: ChzColors.amberLight,
                  height: 1.5,
                ),
              ),
            ),
          ],
          if (!delivered) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0x1FEF4444),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x55EF4444)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'سبب الرفض',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: ChzColors.redLight,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    done.reason.trim().isEmpty
                        ? PickupService.defaultReturnReason
                        : done.reason.trim(),
                    style: const TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (done.partial) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0x1FF59E0B),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0x55F59E0B)),
              ),
              child: const Text(
                '⚠️ تم تحديث الطلب، لكن تعذّر تعليم الرمز كمستخدم. أعد المحاولة أو أبلغ الإدارة إذا تكررت الرسالة.',
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: ChzColors.amberLight,
                  height: 1.55,
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          GradientButton(
            label: 'التحقق من عميل آخر',
            icon: Icons.refresh_rounded,
            gradient:
                delivered ? ChzColors.greenGradient : ChzColors.brandGradient,
            expand: true,
            fontSize: 15,
            padding: const EdgeInsets.symmetric(vertical: 15),
            onPressed: onNew,
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── used card ─────────────────────────

class _UsedCard extends StatelessWidget {
  const _UsedCard({required this.ticket, required this.onNew});

  final PickupTicket ticket;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    String statusText;
    if (t.wasDelivered) {
      statusText = 'تم استخدامه لتأكيد تسليم الطلب';
    } else if (t.wasReturned) {
      statusText = 'تم استخدامه لتسجيل الرفض والإرجاع';
    } else {
      statusText = 'تم استخدام هذا الرمز في عملية سابقة';
    }
    return ChzCard(
      padding: const EdgeInsets.all(20),
      borderColor: const Color(0x66F59E0B),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x26F59E0B),
                border: Border.all(color: const Color(0x99F59E0B), width: 1.6),
              ),
              child: const Icon(
                Icons.block_rounded,
                color: ChzColors.amberLight,
                size: 36,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'الرمز مستخدم مسبقاً',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            statusText,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: ChzColors.violetSoft,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0x149B4DFF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ChzColors.borderSoft),
            ),
            child: Column(
              children: [
                _InfoRow(
                  icon: '📋',
                  label: 'رقم الطلب',
                  value: '#${t.shortId}',
                ),
                if (t.usedAt != null) ...[
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: '🕒',
                    label: 'وقت الاستخدام',
                    value: formatDateTime(t.usedAt),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          GradientButton(
            label: 'التحقق من رمز آخر',
            icon: Icons.refresh_rounded,
            expand: true,
            fontSize: 15,
            padding: const EdgeInsets.symmetric(vertical: 15),
            onPressed: onNew,
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── reject dialog ─────────────────────────

class _RejectDialog extends StatefulWidget {
  const _RejectDialog({required this.ticket});

  final PickupTicket ticket;

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  late final TextEditingController _reasonCtrl;

  @override
  void initState() {
    super.initState();
    _reasonCtrl = TextEditingController(text: PickupService.defaultReturnReason);
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  void _pickPreset(String value) {
    setState(() {
      _reasonCtrl.text = value;
      _reasonCtrl.selection = TextSelection.collapsed(offset: value.length);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          decoration: BoxDecoration(
            gradient: ChzColors.darkGradient,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ChzColors.border),
          ),
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '↩️ رفض الاستلام / إرجاع الطلب',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'الطلب #${t.shortId} — ${t.customerName}\nسيتم إعلام المندوب لاستلام البضاعة من النقطة، ولن يُسجَّل الطلب كمسلَّم.',
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: ChzColors.violetSoft,
                    height: 1.65,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'سبب الرفض',
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: ChzColors.violet,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in PickupService.returnReasonPresets)
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _pickPreset(p),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: _reasonCtrl.text.trim() == p
                                ? const Color(0x4D9B4DFF)
                                : const Color(0x1F9B4DFF),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: _reasonCtrl.text.trim() == p
                                  ? ChzColors.purple
                                  : ChzColors.border,
                            ),
                          ),
                          child: Text(
                            p,
                            style: const TextStyle(
                              fontFamily: 'Tajawal',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: ChzColors.violetSoft,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _reasonCtrl,
                  maxLines: 2,
                  inputFormatters: [LengthLimitingTextInputFormatter(140)],
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.5,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'اكتب سبب الرفض...',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'إلغاء',
                        style: TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: ChzColors.violet,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GradientButton(
                      label: 'تأكيد الرفض والإرجاع',
                      icon: Icons.undo_rounded,
                      gradient: ChzColors.redGradient,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      onPressed: () => Navigator.of(context)
                          .pop(_reasonCtrl.text.trim()),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
