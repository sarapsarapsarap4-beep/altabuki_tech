import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/session.dart';
import '../main.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int index = 0;
  final titles = const ['الرئيسية', 'الشبكات', 'مشترياتي', 'المحفظة', 'حسابي'];
  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomePage(),
      const NetworksPage(),
      const PurchasesPage(),
      const WalletPage(),
      AccountPage(onLogout: () async {
        await Session.clear();
        if (mounted) Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
      }),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          const Icon(Icons.cell_tower_rounded, color: brandTeal),
          const SizedBox(width: 8),
          Text(titles[index], style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
      ),
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (v) => setState(() => index = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.wifi), label: 'الشبكات'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'مشترياتي'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), label: 'المحفظة'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'حسابي'),
        ],
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) {
    final name = Session.user?['first_name'] ?? 'عميلنا';
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [brandNavy, brandTeal], begin: Alignment.topRight, end: Alignment.bottomLeft),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('مرحباً $name', style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('كل خدمات الاتصالات والإنترنت في مكان واحد', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 18),
          const Text('محفظتك', style: TextStyle(color: Colors.white70)),
          const Text('يتم تحميل الرصيد من الخادم', style: TextStyle(color: Colors.white, fontSize: 16)),
        ]),
      ),
      const SizedBox(height: 20),
      const SectionTitle('الخدمات السريعة'),
      GridView.count(
        crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1.8, mainAxisSpacing: 10, crossAxisSpacing: 10,
        children: const [
          QuickTile(icon: Icons.wifi, title: 'شراء كروت الإنترنت'),
          QuickTile(icon: Icons.phone_android, title: 'شحن الاتصالات'),
          QuickTile(icon: Icons.hub_outlined, title: 'معرض شبكاتي'),
          QuickTile(icon: Icons.account_balance_wallet, title: 'المحفظة'),
        ],
      ),
      const SizedBox(height: 16),
      const SectionTitle('الخدمات المتاحة'),
      const InfoCard(icon: Icons.network_wifi, title: 'شبكات الإنترنت', subtitle: 'تصفح الشبكات المعتمدة والباقات المتاحة.'),
      const InfoCard(icon: Icons.sim_card, title: 'خدمات الاتصالات', subtitle: 'يمن موبايل، سبأفون، YOU، والهاتف الثابت.'),
      const InfoCard(icon: Icons.shield_outlined, title: 'دفع آمن', subtitle: 'تُعالج المدفوعات والعمليات المالية عبر الخادم.'),
    ]);
  }
}

class NetworksPage extends StatefulWidget {
  const NetworksPage({super.key});
  @override
  State<NetworksPage> createState() => _NetworksPageState();
}
class _NetworksPageState extends State<NetworksPage> {
  List<dynamic> items = [];
  bool busy = true;
  String? error;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    setState(() { busy = true; error = null; });
    try {
      final data = await Api.get('/api/networks');
      items = (data['networks'] as List? ?? []);
    } catch (e) { error = e.toString(); }
    if (mounted) setState(() => busy = false);
  }
  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: load,
    child: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('الشبكات المعتمدة', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      if (busy) const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator())),
      if (error != null) EmptyState(message: error!, onRetry: load),
      if (!busy && error == null && items.isEmpty) const EmptyState(message: 'لا توجد شبكات معتمدة حالياً.'),
      ...items.map((n) => InfoCard(icon: Icons.wifi, title: '${n['name'] ?? 'شبكة'}', subtitle: '${n['city'] ?? ''} • ${n['description'] ?? ''}')),
      const SizedBox(height: 16),
      FilledButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NetworkRequestPage())), icon: const Icon(Icons.add), label: const Text('أضف شبكتك مجاناً')),
    ]),
  );
}

class NetworkRequestPage extends StatefulWidget {
  const NetworkRequestPage({super.key});
  @override
  State<NetworkRequestPage> createState() => _NetworkRequestPageState();
}
class _NetworkRequestPageState extends State<NetworkRequestPage> {
  final name = TextEditingController(), description = TextEditingController(), governorate = TextEditingController(), city = TextEditingController(), phone = TextEditingController();
  bool busy = false;
  @override
  void dispose() { name.dispose(); description.dispose(); governorate.dispose(); city.dispose(); phone.dispose(); super.dispose(); }
  Future<void> send() async {
    if (name.text.trim().isEmpty || phone.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      await Api.post('/api/network-requests', {'name': name.text.trim(), 'description': description.text.trim(), 'governorate': governorate.text.trim(), 'city': city.text.trim(), 'contact_phone': phone.text.trim()});
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إرسال طلب الشبكة للمراجعة'))); Navigator.pop(context); }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('تسجيل شبكة جديدة')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('سيظل حسابك حساب عميل حتى موافقة الإدارة على طلب الشبكة.', style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 14),
      TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الشبكة *')),
      const SizedBox(height: 10),
      TextField(controller: description, decoration: const InputDecoration(labelText: 'وصف الشبكة')),
      const SizedBox(height: 10),
      TextField(controller: governorate, decoration: const InputDecoration(labelText: 'المحافظة')),
      const SizedBox(height: 10),
      TextField(controller: city, decoration: const InputDecoration(labelText: 'المدينة / المنطقة')),
      const SizedBox(height: 10),
      TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم التواصل *')),
      const SizedBox(height: 18),
      FilledButton(onPressed: busy ? null : send, child: busy ? const CircularProgressIndicator() : const Text('إرسال الطلب')),
    ]),
  );
}

class PurchasesPage extends StatelessWidget {
  const PurchasesPage({super.key});
  @override
  Widget build(BuildContext context) => const EmptyState(message: 'ستظهر مشترياتك هنا بعد ربط الخادم وتنفيذ عمليات الشراء.');
}
class WalletPage extends StatefulWidget {
  const WalletPage({super.key});
  @override
  State<WalletPage> createState() => _WalletPageState();
}
class _WalletPageState extends State<WalletPage> {
  String balance = '—';
  String? error;
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final data = await Api.get('/api/wallet'); setState(() => balance = '${data['balance'] ?? 0}'); }
    catch (e) { setState(() => error = e.toString()); }
  }
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(color: brandNavy, borderRadius: BorderRadius.circular(20)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('رصيد المحفظة', style: TextStyle(color: Colors.white70)),
      const SizedBox(height: 8),
      Text('$balance ر.ي', style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold)),
    ])),
    const SizedBox(height: 12),
    if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
    const InfoCard(icon: Icons.add_card, title: 'إيداع رصيد', subtitle: 'ستتوفر طلبات الإيداع والتحقق اليدوي بعد إعداد وسائل الدفع في لوحة الإدارة.'),
    const InfoCard(icon: Icons.history, title: 'سجل الحركات', subtitle: 'تُعرض الحركات المالية المسجلة في دفتر الأستاذ الخاص بالمحفظة.'),
    OutlinedButton(onPressed: load, child: const Text('تحديث الرصيد')),
  ]);
}

class AccountPage extends StatelessWidget {
  final Future<void> Function() onLogout;
  const AccountPage({super.key, required this.onLogout});
  @override
  Widget build(BuildContext context) {
    final u = Session.user ?? {};
    final role = u['role'] ?? 'customer';
    return ListView(padding: const EdgeInsets.all(16), children: [
      CircleAvatar(radius: 36, backgroundColor: brandTeal.withOpacity(.12), child: const Icon(Icons.person, size: 38, color: brandTeal)),
      const SizedBox(height: 12),
      Center(child: Text('${u['first_name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20))),
      Center(child: Text('${u['phone'] ?? ''}', style: const TextStyle(color: Colors.black54))),
      const SizedBox(height: 10),
      InfoCard(icon: Icons.verified_user_outlined, title: 'نوع الحساب', subtitle: role == 'admin' ? 'إدارة' : role == 'network_owner' ? 'مالك شبكة' : 'عميل'),
      if (role == 'network_owner' || role == 'admin') InfoCard(icon: Icons.dashboard_outlined, title: role == 'admin' ? 'لوحة الإدارة' : 'لوحة الشبكة', subtitle: 'تتطلب الواجهات الإدارية صلاحيات صادرة من الخادم.'),
      const SizedBox(height: 12),
      OutlinedButton.icon(onPressed: onLogout, icon: const Icon(Icons.logout), label: const Text('تسجيل الخروج')),
    ]);
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)));
}
class QuickTile extends StatelessWidget {
  final IconData icon; final String title;
  const QuickTile({super.key, required this.icon, required this.title});
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [Icon(icon, color: brandTeal), const SizedBox(width: 9), Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)))])));
}
class InfoCard extends StatelessWidget {
  final IconData icon; final String title; final String subtitle;
  const InfoCard({super.key, required this.icon, required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) => Card(child: ListTile(leading: CircleAvatar(backgroundColor: brandTeal.withOpacity(.12), child: Icon(icon, color: brandTeal)), title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text(subtitle)));
}
class EmptyState extends StatelessWidget {
  final String message; final Future<void> Function()? onRetry;
  const EmptyState({super.key, required this.message, this.onRetry});
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.cloud_off_outlined, size: 42, color: Colors.black38),
    const SizedBox(height: 12),
    Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
    if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
  ])));
}
