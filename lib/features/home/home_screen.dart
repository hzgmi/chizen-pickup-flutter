import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/build_info.dart';
import '../../state/pickup_controller.dart';
import '../../widgets/common.dart';
import '../history/history_view.dart';
import '../verify/verify_view.dart';

class _TabSpec {
  const _TabSpec(this.label, this.icon);

  final String label;
  final IconData icon;
}

const List<_TabSpec> _tabs = <_TabSpec>[
  _TabSpec('التحقق', Icons.qr_code_scanner_rounded),
  _TabSpec('السجل', Icons.history_rounded),
  _TabSpec('حول', Icons.info_outline_rounded),
];

class PickupHome extends StatefulWidget {
  const PickupHome({super.key, required this.controller});

  final PickupController controller;

  @override
  State<PickupHome> createState() => _PickupHomeState();
}

class _PickupHomeState extends State<PickupHome> {
  int _tab = 0;

  void _select(int index) {
    if (index == _tab) return;
    FocusScope.of(context).unfocus();
    setState(() => _tab = index);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).width >= 980;
        final pages = IndexedStack(
          index: _tab,
          children: [
            VerifyView(controller: widget.controller),
            HistoryView(controller: widget.controller),
            _AboutView(controller: widget.controller),
          ],
        );
        final body = Column(
          children: [
            _Header(controller: widget.controller),
            Expanded(child: pages),
          ],
        );
        return Scaffold(
          backgroundColor: ChzColors.bg,
          body: Container(
            decoration: const BoxDecoration(gradient: ChzColors.scaffoldGradient),
            child: SafeArea(
              child: wide
                  ? Row(
                      children: [
                        _SideRail(selected: _tab, onSelect: _select),
                        Expanded(child: body),
                      ],
                    )
                  : body,
            ),
          ),
          bottomNavigationBar: wide
              ? null
              : _BottomBar(selected: _tab, onSelect: _select),
        );
      },
    );
  }
}

// ───────────────────────── header ─────────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.controller});

  final PickupController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: Color(0xCC0A0825),
        border: Border(
          bottom: BorderSide(color: ChzColors.borderSoft, width: 1),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Row(
            children: [
              const ChzLogo(size: 42, radius: 12, withShadow: true),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const ChzGradientText(
                          'CHIZEN',
                          style: TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'PICKUP',
                          style: TextStyle(
                            fontFamily: 'Tajawal',
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: ChzColors.violetSoft,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'نقطة الاستلام — التحقق من رمز العميل',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: ChzColors.violet,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0x2622C55E),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0x5522C55E)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 7,
                      height: 7,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: ChzColors.greenLight,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'متصل',
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: ChzColors.greenLight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── mobile bottom bar ─────────────────────────

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0D0A26),
        border: Border(
          top: BorderSide(color: ChzColors.borderSoft, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Expanded(
                  child: _BottomItem(
                    spec: _tabs[i],
                    active: i == selected,
                    onTap: () => onSelect(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomItem extends StatelessWidget {
  const _BottomItem({
    required this.spec,
    required this.active,
    required this.onTap,
  });

  final _TabSpec spec;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              gradient: active ? ChzColors.brandGradient : null,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  spec.icon,
                  size: 21,
                  color: active ? Colors.white : ChzColors.violet,
                ),
                const SizedBox(height: 3),
                Text(
                  spec.label,
                  style: TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: active ? Colors.white : ChzColors.violet,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── desktop side rail ─────────────────────────

class _SideRail extends StatelessWidget {
  const _SideRail({required this.selected, required this.onSelect});

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 216,
      decoration: const BoxDecoration(
        color: Color(0xB30A0825),
        border: Border(
          left: BorderSide(color: ChzColors.borderSoft, width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'القائمة',
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: ChzColors.violet,
              ),
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < _tabs.length; i++) ...[
            _RailItem(
              spec: _tabs[i],
              active: i == selected,
              onTap: () => onSelect(i),
            ),
            const SizedBox(height: 8),
          ],
          const Spacer(),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'CHIZEN Pickup 1.0.0\nنقطة الاستلام',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: ChzColors.violet,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.spec,
    required this.active,
    required this.onTap,
  });

  final _TabSpec spec;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(13);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: active ? ChzColors.brandGradient : null,
          color: active ? null : const Color(0x149B4DFF),
          borderRadius: radius,
          border: Border.all(
            color: active ? Colors.transparent : ChzColors.borderSoft,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(
                  spec.icon,
                  size: 20,
                  color: active ? Colors.white : ChzColors.violet,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    spec.label,
                    style: TextStyle(
                      fontFamily: 'Tajawal',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: active ? Colors.white : ChzColors.violetSoft,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── about view ─────────────────────────

class _AboutView extends StatelessWidget {
  const _AboutView({required this.controller});

  final PickupController controller;

  @override
  Widget build(BuildContext context) {
    var diagPath = '%LOCALAPPDATA%\\CHIZENPickup\\diag.log';
    var isWindows = false;
    try {
      isWindows = Platform.isWindows;
    } catch (_) {
      isWindows = false;
    }
    if (!isWindows) diagPath = '';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChzCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const ChzLogo(size: 72, radius: 20, withShadow: true),
                    const SizedBox(height: 12),
                    const ChzGradientText(
                      'CHIZEN Pickup',
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'تطبيق صاحب نقطة الاستلام',
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: ChzColors.violetSoft,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'إدخال رمز التسليم لقراءة بيانات العميل والطلب والمنتجات، مع تحديد حالة الدفع وتأكيد التسليم أو تسجيل الرفض/الإرجاع.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Tajawal',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ChzColors.violet,
                        height: 1.65,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ToneBadge(
                      label: 'الإصدار 1.0.0 (1)',
                      tone: 'violet',
                      fontSize: 11,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const ChzCard(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionTitle('ماذا يفعل التطبيق؟'),
                    SizedBox(height: 12),
                    _FeatureRow(
                      icon: '🔐',
                      title: 'إدخال رمز التسليم',
                      text: 'أدخل الرمز المكوّن من 6 أرقام الذي يعرضه العميل لإثبات استلامه.',
                    ),
                    _FeatureRow(
                      icon: '👤',
                      title: 'بيانات العميل والطلب',
                      text: 'عرض اسم العميل ورقم الطلب ونقطة الاستلام والمندوب إن وُجد.',
                    ),
                    _FeatureRow(
                      icon: '🛒',
                      title: 'المنتجات وعددها',
                      text: 'قائمة المنتجات مع الكمية لكل منتج وإجمالي عدد القطع والأصناف.',
                    ),
                    _FeatureRow(
                      icon: '💰',
                      title: 'حالة الدفع والمبلغ',
                      text: 'إذا كان الطلب «دفع عند الاستلام» يظهر المبلغ المطلوب تحصيله بوضوح، وإذا كان «مدفوعاً مسبقاً» فلا يظهر أي مبلغ.',
                    ),
                    _FeatureRow(
                      icon: '✅',
                      title: 'تأكيد التسليم أو الرفض',
                      text: 'تأكيد استلام العميل للطلب (مع تسجيل COD إن وُجد) أو تسجيل رفض/إرجاع البضاعة ليستلمها المندوب.',
                    ),
                    _FeatureRow(
                      icon: '🗂️',
                      title: 'سجل محلي',
                      text: 'سجل بآخر 200 عملية على هذا الجهاز مع ملخص يومي للتسليمات والمرتجعات والتحصيل.',
                      last: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ChzCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionTitle('معلومات تقنية'),
                    const SizedBox(height: 12),
                    _MetaRow(label: 'قاعدة البيانات', value: 'Firestore — cheezan-app'),
                    _MetaRow(label: 'بصمة البناء', value: kBuildTag),
                    _MetaRow(
                      label: 'حالة الاتصال',
                      value: controller.bootState == PickupBootState.ready
                          ? 'جاهز'
                          : 'غير جاهز',
                    ),
                    _MetaRow(
                      label: 'العمليات المحفوظة',
                      value: '${controller.history.length}',
                    ),
                    if (diagPath.isNotEmpty)
                      _MetaRow(label: 'سجل التشخيص (ويندوز)', value: diagPath),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'تطبيق مستقل لنقطة الاستلام — لا يتضمن صلاحيات المحاسب أو المنسق أو الإدارة، والعمولات والمبالغ المعتمدة تبقى لدى المحاسبة.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Tajawal',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0x99C4B5FD),
                  height: 1.65,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.text,
    this.last = false,
  });

  final String icon;
  final String title;
  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0x1F9B4DFF),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: ChzColors.borderSoft),
            ),
            child: Text(icon, style: const TextStyle(fontSize: 17)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: ChzColors.violetSoft,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: ChzColors.violet,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
