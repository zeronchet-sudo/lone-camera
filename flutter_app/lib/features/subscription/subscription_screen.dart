import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import '../../core/theme.dart';
import '../../services/subscription_service.dart';

/// lone PRO 订阅页（极简暗黑摄影风格）
class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  List<Package> _packages = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadOfferings();
  }

  Future<void> _loadOfferings() async {
    final packages =
        await ref.read(subscriptionServiceProvider.notifier).getOfferings();
    if (mounted) {
      setState(() {
        _packages = packages;
        _isLoading = false;
      });
    }
  }

  Future<void> _purchase(Package package) async {
    setState(() => _isLoading = true);
    final success = await ref
        .read(subscriptionServiceProvider.notifier)
        .purchasePackage(package);
    if (mounted) {
      setState(() => _isLoading = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('购买成功，已解锁全部相机与权益。')),
        );
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _restorePurchases() async {
    setState(() => _isLoading = true);
    final success = await ref
        .read(subscriptionServiceProvider.notifier)
        .restorePurchases();
    if (mounted) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? '恢复购买成功。' : '未找到可恢复的购买记录。'),
        ),
      );
      if (success) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPro = ref.watch(subscriptionServiceProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('lone PRO'),
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppTheme.primaryColor, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(0.6),
          child: Divider(height: 0.6),
        ),
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            children: [
              const Text(
                'UNLOCK ALL CAMERAS',
                style: TextStyle(
                  color: AppTheme.warmGray,
                  fontSize: 10,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '解锁全部复古相机\n与专属相纸水印',
                style: TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 24,
                  fontWeight: FontWeight.w400,
                  height: 1.35,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 32),
              const _BenefitRow(text: '解锁全部胶片 / CCD / 拍立得虚拟相机'),
              const Divider(),
              const _BenefitRow(text: '全部日期水印、漏光与经典白边相纸边框'),
              const Divider(),
              const _BenefitRow(text: '无额外品牌水印，保留高清原生分辨率出片'),
              const SizedBox(height: 36),
              if (isPro)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceColor,
                    border:
                        Border.all(color: AppTheme.accentColor, width: 0.8),
                  ),
                  child: const Text(
                    '当前已开通 PRO 会员，全部相机与功能均可使用。',
                    style: TextStyle(
                      color: AppTheme.primaryColor,
                      fontSize: 13,
                    ),
                  ),
                )
              else if (!_isLoading && _packages.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceColor,
                    border:
                        Border.all(color: AppTheme.hairlineColor, width: 0.8),
                  ),
                  child: const Text(
                    '当前未配置商店内购商品（开发模式）。正式上架前请接入 StoreKit / Google Play Billing 产品 ID。',
                    style: TextStyle(
                      color: AppTheme.warmGray,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                )
              else
                ..._packages.map(
                  (pkg) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: () => _purchase(pkg),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(pkg.storeProduct.title),
                            Text(pkg.storeProduct.priceString),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Center(
                child: TextButton(
                  onPressed: _isLoading ? null : _restorePurchases,
                  child: const Text(
                    '恢复购买',
                    style: TextStyle(
                      color: AppTheme.warmGray,
                      fontSize: 12,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_isLoading)
            const ColoredBox(
              color: Color(0x880A0A0A),
              child: Center(
                child: CircularProgressIndicator(
                  color: AppTheme.primaryColor,
                  strokeWidth: 1.5,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  final String text;
  const _BenefitRow({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 4,
            color: AppTheme.accentColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppTheme.primaryColor,
                fontSize: 13,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
