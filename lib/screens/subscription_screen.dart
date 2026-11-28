// ============================================================================
// مساعد الاستثمار Flutter - Subscription Screen
// View plans, current subscription, and upgrade
// ============================================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/colors.dart';
import '../theme/app_palette.dart';
import '../theme/typography.dart';
import '../api/client.dart';
import '../widgets/state_view.dart';
import 'webview_screen.dart';
import '../services/subscription_service.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  Future<SubscriptionData?>? _dataFuture;
  bool _subscribing = false;
  String _billingCycle = 'monthly'; // 'monthly' or 'yearly'
  bool _isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _dataFuture = _fetchData();
    _checkAuthAndLoad();
  }

  Future<void> _checkAuthAndLoad() async {
    final isAuth = await api.isAuthenticated();
    if (mounted) {
      setState(() {
        _isLoggedIn = isAuth;
        _dataFuture = _fetchData();
      });
    }
  }

  Future<SubscriptionData?> _fetchData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final activeMarket = prefs.getString('active_market') ?? 'egx';

      final results = await Future.wait([
        api.getSubscriptionPlansV2(market: activeMarket),
        api.getSubscriptionCurrent(),
      ]);

      final rawPlans = results[0];
      final List<Map<String, dynamic>> plansList;
      if (rawPlans is Map) {
        plansList = (rawPlans['plans'] as List?)
                ?.map((e) => Map<String, dynamic>.from(e as Map))
                .toList() ??
            <Map<String, dynamic>>[];
      } else if (rawPlans is List) {
        plansList =
            rawPlans.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } else {
        plansList = <Map<String, dynamic>>[];
      }
      final rawCurrent = results[1];
      final currentSub = rawCurrent is Map<String, dynamic>
          ? rawCurrent
          : (rawCurrent is Map
              ? Map<String, dynamic>.from(rawCurrent)
              : null);

      return SubscriptionData(plans: plansList, currentSub: currentSub);
    } catch (_) {
      return null;
    }
  }

  Future<void> _refresh() async {
    await SubscriptionService.instance.refresh();
    await _checkAuthAndLoad();
    if (mounted) setState(() {});
  }

  Future<void> _subscribeToPlan(
      String planId, Map<String, dynamic>? currentSub) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _subscribing = true;
    });
    try {
      final sub = currentSub?['subscription'] as Map<String, dynamic>?;
      final currentTier = (sub?['tier'] ??
              sub?['plan_name'] ??
              sub?['plan_id'] ??
              currentSub?['tier'] ??
              'free')
          .toString()
          .toLowerCase();
      final result = currentTier != 'free'
          ? await api.upgradeSubscription(planId)
          : await api.subscribeToPlan(planId);

      if (result['success'] == true) {
        messenger.showSnackBar(
          SnackBar(
              content: Text('تم الاشتراك بنجاح!'),
              backgroundColor: AppColors.success),
        );
        await SubscriptionService.instance.refresh();
        _refresh();
      } else {
        messenger.showSnackBar(
          SnackBar(
              content: Text(result['error'] ?? 'فشل الاشتراك'),
              backgroundColor: AppColors.danger),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
            content: Text('حدث خطأ: $e'), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) {
        setState(() {
          _subscribing = false;
        });
      }
    }
  }

  Future<void> _showPaymentMethodDialog(
      Map<String, dynamic> plan, Map<String, dynamic>? currentSub) async {
    final planId = (plan['tier'] ?? plan['id'] ?? '').toString();
    final displayPrice = (plan['price_local'] as num?)?.toDouble() ??
        (plan['price_egp'] as num?)?.toDouble() ??
        (plan['price'] as num?)?.toDouble() ??
        0.0;
    final paymentAmountEgp =
        (plan['price_egp'] as num?)?.toDouble() ?? displayPrice;
    final currency = (plan['currency'] ?? 'EGP').toString();
    final originalPrice = (plan['original_price_local'] as num?)?.toDouble();
    final discountPct = (plan['discount_pct'] as num?)?.toInt();
    final planName = plan['name_ar'] ?? plan['name'] ?? '';

    if (paymentAmountEgp <= 0.0) {
      _subscribeToPlan(planId, currentSub);
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: context.palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'اختر طريقة الدفع للاشتراك في $planName',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: context.palette.text),
                ),
                SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      'المبلغ: ${displayPrice.toStringAsFixed(0)} $currency',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary),
                    ),
                    if (originalPrice != null &&
                        originalPrice > displayPrice) ...[
                      SizedBox(width: 8),
                      Text(
                        '${originalPrice.toStringAsFixed(0)} $currency',
                        style: TextStyle(
                            fontSize: 13,
                            color: context.palette.textMuted,
                            decoration: TextDecoration.lineThrough),
                      ),
                      if (discountPct != null && discountPct > 0) ...[
                        SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.success,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '-$discountPct%',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.white),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
                SizedBox(height: 4),
                Text(
                  'سيتم الدفع بالجنيه المصري (EGP) عبر PayMob',
                  style: TextStyle(fontSize: 11, color: context.palette.textMuted),
                ),
                SizedBox(height: 20),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primaryMuted,
                    child: Icon(Icons.credit_card, color: AppColors.primary),
                  ),
                  title: Text('بطاقة ائتمان / محفظة إلكترونية (PayMob)',
                      style: TextStyle(color: context.palette.text)),
                  subtitle: Text('دفع فوري آمن عبر الإنترنت',
                      style:
                          TextStyle(fontSize: 11, color: context.palette.textMuted)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _processPaymobPayment(planId, paymentAmountEgp);
                  },
                ),
                Divider(color: context.palette.border),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.successLight,
                    child: Icon(Icons.send_rounded, color: AppColors.success),
                  ),
                  title: Text('تحويل مباشر عبر InstaPay',
                      style: TextStyle(color: context.palette.text)),
                  subtitle: Text('تفعيل يدوي سريع بالرقم المرجعي',
                      style:
                          TextStyle(fontSize: 11, color: context.palette.textMuted)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showInstapayDialog(planId, paymentAmountEgp);
                  },
                ),
                Divider(color: context.palette.border),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.infoLight,
                    child: Icon(Icons.shop_two_outlined, color: AppColors.info),
                  ),
                  title: Text('شراء عبر Google Play',
                      style: TextStyle(color: context.palette.text)),
                  subtitle: Text('غير متاح حالياً',
                      style:
                          TextStyle(fontSize: 11, color: context.palette.textMuted)),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.warning,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'قريباً',
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.white),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content:
                            Text('Google Play غير متاح حالياً، سيتم تفعيله قريباً'),
                        backgroundColor: AppColors.warning,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _processPaymobPayment(
      String planId, double paymentAmountEgp) async {
    setState(() {
      _subscribing = true;
    });
    try {
      final result = await api.createPaymobPayment(
        amount: paymentAmountEgp,
        currency: 'EGP',
        planId: planId,
      );

      final paymentUrl =
          result['payment_url'] ?? result['iframe_url'] ?? result['url'];
      if (paymentUrl != null && paymentUrl.toString().isNotEmpty) {
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => WebViewScreen(initialUrl: paymentUrl.toString()),
          ),
        );
        await SubscriptionService.instance.refresh();
        _refresh();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'جاري معالجة الدفع... سيتم تحديث اشتراكك فور استلام التأكيد.'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        throw Exception(result['error'] ?? 'رابط الدفع غير متوفر حالياً');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('فشل الدفع عبر PayMob: $e'),
            backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) {
        setState(() {
          _subscribing = false;
        });
      }
    }
  }

  void _showInstapayDialog(String planId, double paymentAmountEgp) {
    final txCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: context.palette.surface,
            title: Text('الدفع عبر InstaPay',
                style: TextStyle(
                    color: context.palette.text, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الرجاء إرسال قيمة الاشتراك إلى عنوان InstaPay التالي:',
                    style:
                        TextStyle(fontSize: 12, color: context.palette.textSecondary),
                  ),
                  SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.palette.surfaceMuted,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: context.palette.border),
                    ),
                    child: const SelectableText(
                      'investassist@instapay',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryGlow),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'المبلغ المطلوب: ${paymentAmountEgp.toStringAsFixed(0)} EGP',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'بعد التحويل، أدخل الرقم المرجعي للمعاملة (Reference ID):',
                    style:
                        TextStyle(fontSize: 12, color: context.palette.textSecondary),
                  ),
                  SizedBox(height: 8),
                  TextField(
                    controller: txCtrl,
                    style: TextStyle(color: AppColors.white),
                    decoration: InputDecoration(
                      hintText: 'مثال: 489201837591',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final txHash = txCtrl.text.trim();
                  if (txHash.isEmpty) return;
                  final messenger = ScaffoldMessenger.of(dialogContext);
                  Navigator.pop(dialogContext);

                  if (!mounted) return;
                  setState(() {
                    _subscribing = true;
                  });
                  try {
                    final verifyRes = await api.verifyInstapayPayment(txHash);
                    if (verifyRes['success'] == true) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                              'تم إرسال إيصال التحويل بنجاح! سيتم مراجعته وتفعيل حسابك خلال دقائق.'),
                          backgroundColor: AppColors.success,
                        ),
                      );
                      await SubscriptionService.instance.refresh();
                      _refresh();
                    } else {
                      throw Exception(
                          verifyRes['error'] ?? 'فشل التحقق من الإيصال');
                    }
                  } catch (e) {
                    messenger.showSnackBar(
                      SnackBar(
                          content: Text('حدث خطأ: $e'),
                          backgroundColor: AppColors.danger),
                    );
                  } finally {
                    if (mounted) {
                      setState(() {
                        _subscribing = false;
                      });
                    }
                  }
                },
                child: Text('تأكيد وإرسال'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _startTrial() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _subscribing = true;
    });
    try {
      final result = await api.startTrial();
      if (result['success'] == true) {
        messenger.showSnackBar(
          SnackBar(
              content: Text('تم تفعيل الفترة التجريبية!'),
              backgroundColor: AppColors.success),
        );
        await SubscriptionService.instance.refresh();
        _refresh();
      } else {
        messenger.showSnackBar(
          SnackBar(
              content: Text(result['error'] ?? 'فشل تفعيل التجربة'),
              backgroundColor: AppColors.danger),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
            content: Text('حدث خطأ: $e'), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) {
        setState(() {
          _subscribing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: context.palette.background,
        appBar: AppBar(
          backgroundColor: context.palette.surface,
          elevation: 0,
          title: Text('الباقات والاشتراكات',
              style:
                  TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
          leading: IconButton(
            icon: Icon(Icons.close_rounded, size: 24),
            tooltip: 'إغلاق والعودة',
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else {
                Navigator.pushReplacementNamed(context, '/home');
              }
            },
          ),
          actions: [
            if (!_isLoggedIn)
              TextButton.icon(
                onPressed: () {
                  Navigator.pushNamed(context, '/auth');
                },
                icon: Icon(Icons.login_rounded,
                    size: 18, color: AppColors.primary),
                label: Text(
                  'تسجيل الدخول',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
          ],
        ),
        body: FutureBuilder<SubscriptionData?>(
          future: _dataFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              );
            }
            if (snapshot.hasError || snapshot.data == null) {
              return StateView(
                  error: snapshot.hasError
                      ? snapshot.error.toString()
                      : 'فشل تحميل الاشتراكات',
                  onRetry: _refresh);
            }

            final data = snapshot.data!;
            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _refresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const HeaderCard(
                      icon: Icons.card_membership,
                      title: 'الاشتراكات',
                      subtitle: 'اختر الخطة المناسبة لاحتياجاتك',
                    ),
                    SizedBox(height: 16),
                    _buildBillingToggle(),
                    SizedBox(height: 16),
                    if (data.currentSub != null) ...[
                      _buildCurrentSubscription(data.currentSub!),
                      SizedBox(height: 20),
                    ],
                    _buildFilteredPlans(data.plans, data.currentSub),
                    SizedBox(height: 16),
                    _buildTrialButton(data.currentSub),
                    SizedBox(height: 90),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBillingToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _billingCycle = 'monthly'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _billingCycle == 'monthly'
                      ? AppColors.primary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  'شهري',
                  style: TextStyle(
                    color: _billingCycle == 'monthly'
                        ? AppColors.white
                        : context.palette.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _billingCycle = 'yearly'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _billingCycle == 'yearly'
                      ? AppColors.primary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  'سنوي',
                  style: TextStyle(
                    color: _billingCycle == 'yearly'
                        ? AppColors.white
                        : context.palette.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentSubscription(Map<String, dynamic> currentSub) {
    final sub = currentSub['subscription'] as Map<String, dynamic>?;
    final tier = (sub?['tier'] ??
            sub?['plan_name'] ??
            sub?['plan_id'] ??
            currentSub['tier'] ??
            'free')
        .toString()
        .toLowerCase();
    final expiresAt = sub?['expires_at'] ?? currentSub['expires_at'];
    final isActive = sub?['status'] == 'active' ||
        sub?['status'] == 'trialing' ||
        (sub == null && tier == 'free');

    // Trial info
    final trial = currentSub['trial'] as Map<String, dynamic>?;
    final isInTrial =
        sub?['is_in_trial'] == true || trial?['is_in_trial'] == true;
    final isTrialExpired = sub?['is_trial_expired'] == true ||
        trial?['is_trial_expired'] == true;
    final daysLeftInTrial = sub?['days_left_in_trial'] ?? trial?['days_left'];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          isActive ? AppColors.primaryDark : context.palette.textMuted,
          isActive ? AppColors.primary : context.palette.textSecondary,
        ]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text('الاشتراك الحالي',
              style: TextStyle(
                  fontSize: 14, color: AppColors.white.withValues(alpha: 0.7))),
          SizedBox(height: 8),
          Text(
            _getPlanNameAr(tier),
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.white),
          ),
          if (isInTrial && !isTrialExpired && daysLeftInTrial != null) ...[
            SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.warning),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.timer, color: AppColors.warning, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'فترة تجريبية: $daysLeftInTrial يوم متبقٍ',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.warning),
                  ),
                ],
              ),
            ),
          ] else if (expiresAt != null) ...[
            SizedBox(height: 8),
            Text(
              'ينتهي: $expiresAt',
              style: TextStyle(
                  fontSize: 12, color: AppColors.white.withValues(alpha: 0.7)),
            ),
          ],
          SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: isActive ? AppColors.success : AppColors.danger,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              isActive ? 'نشط' : 'منتهي',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilteredPlans(
      List<Map<String, dynamic>> plans, Map<String, dynamic>? currentSub) {
    // Filter by billing cycle and exclude b2b_* enterprise plans
    final filteredPlans = plans.where((plan) {
      final tier = (plan['tier'] ?? plan['id'] ?? '').toString().toLowerCase();
      if (tier.startsWith('b2b_')) return false; // Hide enterprise plans
      final cycle =
          (plan['billing_cycle'] ?? 'monthly').toString().toLowerCase();
      return cycle == _billingCycle;
    }).toList();

    if (filteredPlans.isEmpty) {
      return const StateView(
          empty: true, emptyMessage: 'لا توجد خطط متاحة لهذه الدورة');
    }

    return Column(
      children: filteredPlans
          .map((plan) => _buildPlanCard(
              plan, currentSub, _subscribing, _showPaymentMethodDialog))
          .toList(),
    );
  }

  Widget _buildTrialButton(Map<String, dynamic>? currentSub) {
    // Only show trial button if user is free AND not in trial AND trial not expired
    final sub = currentSub?['subscription'] as Map<String, dynamic>?;
    final tier = (sub?['tier'] ??
            sub?['plan_name'] ??
            sub?['plan_id'] ??
            currentSub?['tier'] ??
            'free')
        .toString()
        .toLowerCase();
    final trial = currentSub?['trial'] as Map<String, dynamic>?;
    final isInTrial =
        trial?['is_in_trial'] == true || sub?['is_in_trial'] == true;
    final isTrialExpired =
        trial?['is_trial_expired'] == true || sub?['is_trial_expired'] == true;
    final isFree = tier == 'free' || tier == 'free_user';

    if (!isFree || isInTrial || isTrialExpired) {
      return SizedBox.shrink();
    }

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: _subscribing ? null : _startTrial,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: AppColors.primary),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: _subscribing
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    color: AppColors.primary, strokeWidth: 2))
            : Text('تجربة مجانية لمدة 7 أيام',
                style: TextStyle(
                    color: AppColors.primary, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _buildPlanCard(
      Map<String, dynamic> plan,
      Map<String, dynamic>? currentSub,
      bool subscribing,
      void Function(Map<String, dynamic> plan, Map<String, dynamic>? currentSub)
          onShowPayment) {
    final id = (plan['tier'] ?? plan['id'] ?? '').toString();
    final name = plan['name'] ?? '';
    final nameAr = plan['name_ar'] ?? name;
    final displayPrice = (plan['price_local'] as num?)?.toDouble() ??
        (plan['price_egp'] as num?)?.toDouble() ??
        (plan['price'] as num?)?.toDouble() ??
        0.0;
    final originalPrice = (plan['original_price_local'] as num?)?.toDouble();
    final discountPct = (plan['discount_pct'] as num?)?.toInt();
    final currency = (plan['currency'] ?? 'EGP').toString();
    final features =
        (plan['features'] as List?)?.map((e) => e.toString()).toList() ??
            <String>[];
    final isPopular = plan['popular'] == true || plan['is_popular'] == true;

    final sub = currentSub?['subscription'] as Map<String, dynamic>?;
    final currentPlanId =
        sub?['plan_id'] ?? sub?['plan_name'] ?? currentSub?['tier'];
    final isCurrentPlan = currentPlanId == id;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPopular ? AppColors.primary : context.palette.border,
          width: isPopular ? 2 : 1,
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isPopular ? AppColors.primaryMuted : context.palette.surfaceMuted,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nameAr.toString(),
                          style: AppTypography.titleMedium(context)),
                      if (isPopular) ...[
                        SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text('الأكثر شعبية',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.white)),
                        ),
                      ],
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (originalPrice != null &&
                            originalPrice > displayPrice) ...[
                          Text(
                            '${originalPrice.toStringAsFixed(0)} $currency',
                            style: TextStyle(
                                fontSize: 13,
                                color: context.palette.textMuted,
                                decoration: TextDecoration.lineThrough),
                          ),
                          SizedBox(width: 8),
                        ],
                        Text(
                          displayPrice == 0
                              ? 'مجاني'
                              : '${displayPrice.toStringAsFixed(0)} $currency',
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: context.palette.text),
                        ),
                      ],
                    ),
                    if (displayPrice > 0)
                      Text(
                          '/ ${_billingCycle == 'yearly' ? 'سنوياً' : 'شهرياً'}',
                          style: TextStyle(
                              fontSize: 11, color: context.palette.textMuted)),
                    if (discountPct != null &&
                        discountPct > 0 &&
                        originalPrice != null)
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'خصم $discountPct%',
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppColors.white),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (features.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: features
                    .map((f) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Icon(Icons.check_circle,
                                  size: 16, color: AppColors.success),
                              SizedBox(width: 8),
                              Expanded(
                                  child: Text(f,
                                      style:
                                          AppTypography.bodyMedium(context))),
                            ],
                          ),
                        ))
                    .toList(),
              ),
            ),
          ],
          if (!isCurrentPlan)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed:
                      subscribing ? null : () => onShowPayment(plan, currentSub),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        isPopular ? AppColors.primary : context.palette.surfaceMuted,
                    foregroundColor:
                        isPopular ? AppColors.white : context.palette.text,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(
                    displayPrice == 0 ? 'الخطة الحالية' : 'اشترك الآن',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _getPlanNameAr(String tier) {
    switch (tier.toLowerCase()) {
      case 'free':
        return 'مجاني';
      case 'plus':
        return 'بلس';
      case 'premium':
        return 'بريميوم';
      case 'pro':
        return 'برو';
      case 'vip_pass':
        return 'في آي بي';
      case 'trialing':
      case 'trial':
        return 'فترة تجريبية';
      default:
        return tier;
    }
  }
}

class SubscriptionData {
  final List<Map<String, dynamic>> plans;
  final Map<String, dynamic>? currentSub;

  SubscriptionData({required this.plans, this.currentSub});
}
