import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/session.dart';
import 'app_shell.dart';
import '../main.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool register = false;
  bool busy = false;
  bool obscure = true;
  final phone = TextEditingController();
  final password = TextEditingController();
  final first = TextEditingController();
  final last = TextEditingController();
  final email = TextEditingController();

  @override
  void dispose() {
    phone.dispose(); password.dispose(); first.dispose(); last.dispose(); email.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (phone.text.trim().isEmpty || password.text.isEmpty ||
        (register && (first.text.trim().isEmpty || last.text.trim().isEmpty))) {
      _message('يرجى تعبئة الحقول المطلوبة');
      return;
    }
    setState(() => busy = true);
    try {
      final result = await Api.post(register ? '/api/auth/register' : '/api/auth/login', {
        'phone': phone.text.trim(),
        'password': password.text,
        if (register) 'first_name': first.text.trim(),
        if (register) 'last_name': last.text.trim(),
        if (register && email.text.trim().isNotEmpty) 'email': email.text.trim(),
      });
      await Session.save(result['token'].toString(), Map<String, dynamic>.from(result['user'] ?? {}));
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const AppShell()));
    } on ApiException catch (e) {
      _message(e.message);
    } catch (_) {
      _message('حدث خطأ غير متوقع. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 20),
                  Container(
                    height: 86, width: 86,
                    decoration: BoxDecoration(color: brandNavy, borderRadius: BorderRadius.circular(25)),
                    child: const Icon(Icons.cell_tower_rounded, color: Colors.white, size: 48),
                  ),
                  const SizedBox(height: 18),
                  const Text('بقشات تك', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: brandNavy)),
                  const Text('التبوكي تيليكوم', style: TextStyle(fontSize: 16, color: brandTeal)),
                  const SizedBox(height: 28),
                  Text(register ? 'إنشاء حساب جديد' : 'مرحباً بعودتك', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  if (register) ...[
                    TextField(controller: first, decoration: const InputDecoration(labelText: 'الاسم الأول')),
                    const SizedBox(height: 11),
                    TextField(controller: last, decoration: const InputDecoration(labelText: 'اسم العائلة')),
                    const SizedBox(height: 11),
                    TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'البريد الإلكتروني (اختياري)')),
                    const SizedBox(height: 11),
                  ],
                  TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الهاتف', prefixIcon: Icon(Icons.phone))),
                  const SizedBox(height: 11),
                  TextField(
                    controller: password, obscureText: obscure,
                    decoration: InputDecoration(labelText: 'كلمة المرور', prefixIcon: const Icon(Icons.lock_outline), suffixIcon: IconButton(icon: Icon(obscure ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => obscure = !obscure))),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    style: FilledButton.styleFrom(backgroundColor: brandTeal, padding: const EdgeInsets.symmetric(vertical: 15)),
                    child: busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(register ? 'إنشاء الحساب' : 'تسجيل الدخول'),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => setState(() => register = !register),
                    child: Text(register ? 'لديك حساب؟ تسجيل الدخول' : 'ليس لديك حساب؟ أنشئ حساباً'),
                  ),
                  const SizedBox(height: 14),
                  const Text('بالتسجيل، يبدأ حسابك كعميل. صلاحيات مالك الشبكة والإدارة تُمنح من الخادم فقط.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, fontSize: 12)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
