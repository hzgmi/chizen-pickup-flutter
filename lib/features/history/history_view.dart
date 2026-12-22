import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/pickup_models.dart';
import '../../state/pickup_controller.dart';
import '../../widgets/common.dart';

class HistoryView extends StatelessWidget {
  const HistoryView({super.key, required this.controller});

  final PickupController controller;

  Future<void> _clearAll(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: 'مسح السجل بالكامل؟',
      message:
          'سيتم حذف كل العمليات المحفوظة على هذا الجهاز فقط. لن تتأثر بيانات الطلبات في النظام.',
      confirmLabel: 'مسح الكل',
      danger: true,
    );
    if (ok) await controller.clearHistory();
  }

  Future<void> _removeOne(
    BuildContext context,
    PickupHistoryEntry entry,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: 'حذف العملية من السجل؟',
      message:
          'الطلب #${entry.displayOrderNumber} — ${entry.customerName}\nسيتم حذفها من هذا الجهاز فقط.',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (ok) await controller.removeHistory(entry.id);
  }

  @override
  Widget build(BuildContext context) {
    final history = controller.history;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: SectionTitle('سجل العمليات على هذا الجهاز'),
                  ),
                  if (history.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => _clearAll(context),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 17,
                        color: ChzColors.redLight,
                      ),
                      label: const Text(
                        'مسح السجل',
                        style: TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: ChzColors.redLight,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StatBox(
                      icon: '✅',
                      label: 'تسليمات اليوم',
                      value: '${controller.todayDelivered}',
                      color: ChzColors.greenLight,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatBox(
                      icon: '↩️',
                      label: 'مرتجعات اليوم',
                      value: '${controller.todayReturned}',
                      color: ChzColors.amberLight,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatBox(
                      icon: '💰',
                      label: 'تحصيل COD اليوم',
                      value: formatMoney(controller.todayCodCollected),
                      color: ChzColors.goldLight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (history.isEmpty)
                const ChzCard(
                  padding: EdgeInsets.symmetric(vertical: 18, horizontal: 14),
                  child: EmptyState(
                    icon: '🗂️',
                    text:
                        'لا توجد عمليات محفوظة بعد\nستظهر هنا عمليات التسليم والرفض التي تنفذها من هذا الجهاز',
                    padding: EdgeInsets.symmetric(vertical: 22, horizontal: 8),
                  ),
                )
              else
                for (final entry in history) ...[
                  _HistoryCard(
                    entry: entry,
                    onDelete: () => _removeOne(context, entry),
                  ),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 16),
              const Text(
                'السجل محفوظ محلياً على هذا الجهاز فقط (آخر 200 عملية).',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0x99C4B5FD),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final String icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        gradient: ChzColors.darkGradient,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ChzColors.borderSoft),
      ),
      child: Column(
        children: [
          Text(icon, style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: color,
                height: 1.15,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: ChzColors.violet,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.entry, required this.onDelete});

  final PickupHistoryEntry entry;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final delivered = entry.delivered;
    final showAmount = delivered && entry.isCod;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      decoration: BoxDecoration(
        gradient: ChzColors.darkGradient,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: delivered
              ? const Color(0x5522C55E)
              : const Color(0x55F59E0B),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: delivered
                  ? ChzColors.greenGradient
                  : ChzColors.amberGradient,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              delivered ? Icons.check_rounded : Icons.undo_rounded,
              color: Colors.white,
              size: 23,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '#${entry.displayOrderNumber}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Tajawal',
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    ToneBadge(
                      label: delivered ? 'تم التسليم' : 'رفض / إرجاع',
                      tone: delivered ? 'green' : 'amber',
                      fontSize: 10,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  entry.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: ChzColors.violetSoft,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  formatDateTime(entry.at),
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: ChzColors.violet,
                  ),
                ),
                if (showAmount) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x26F59E0B),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0x55F59E0B)),
                    ),
                    child: Text(
                      '💰 COD محصّل: ${formatMoney(entry.codAmount)}',
                      style: const TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: ChzColors.goldLight,
                      ),
                    ),
                  ),
                ] else if (delivered) ...[
                  const SizedBox(height: 6),
                  const Text(
                    'بدون تحصيل نقدي',
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: ChzColors.greenLight,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 2),
          IconButton(
            onPressed: onDelete,
            tooltip: 'حذف من السجل',
            icon: const Icon(Icons.close_rounded, size: 16),
            color: const Color(0x99C4B5FD),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          ),
        ],
      ),
    );
  }
}
