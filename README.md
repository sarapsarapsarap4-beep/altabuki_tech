# Baqshat Tech – التبوكي تيليكوم

مشروع مستقل لتطبيق Android مبني بـ Flutter مع خادم API مبني بـ Flask.

## محتويات المشروع

- `lib/`: تطبيق Flutter عربي RTL.
- `backend/`: خادم Flask وقاعدة SQLite.
- `.github/workflows/build-apk.yml`: بناء APK تلقائياً عبر GitHub Actions.
- `pubspec.yaml`: اعتماديات Flutter.

## البناء في GitHub

1. ارفع محتويات هذا المجلد إلى مستودع GitHub جديد أو مستودع مستقل.
2. افتح تبويب **Actions**.
3. شغّل **Build Baqshat Tech APK** أو ادفع commit جديداً إلى `main`.
4. بعد نجاح العملية، افتح تشغيل Workflow ثم نزّل Artifact باسم `baqshat-tech-release-apk`.

## إعداد عنوان الخادم

في إعدادات المستودع: Settings → Secrets and variables → Actions → Variables، أضف:

- Name: `API_BASE_URL`
- Value: عنوان HTTPS العام لخادم Flask، مثال `https://api.your-domain.com`

ثم أعد تشغيل Workflow. لا تستخدم `127.0.0.1` أو عنوان Termux المحلي داخل APK؛ الهاتف لن يستطيع الوصول إلى localhost الخاص بخادم Termux من الإنترنت.

## تشغيل الخادم محلياً في Termux

```bash
pkg update
pkg install python -y
cd backend
python -m pip install -r requirements.txt
export BAQSHAT_SECRET='ضع-سراً-طويلاً-وعشوائياً-هنا'
python app.py
```

للتجربة المحلية من نفس الهاتف، عنوان API هو `http://127.0.0.1:5000`. لبناء APK للاختبار المحلي استخدم:

```bash
flutter build apk --release --dart-define=API_BASE_URL=http://127.0.0.1:5000
```

هذا العنوان يعمل فقط عندما يكون الخادم على نفس الجهاز الذي يشغّل التطبيق. للإنتاج استخدم خادماً عاماً عبر HTTPS.

## ملاحظات أمنية وتشغيلية مهمة

- التسجيل ينشئ حساباً بدور `customer` فقط. لا يقبل الخادم دور الحساب من التطبيق.
- صلاحيات الإدارة ومالك الشبكة تُفحص في الخادم.
- كلمات المرور تُخزن باستخدام hash.
- الرموز تحفظ في Android Secure Storage.
- رصيد المحفظة لا يمكن تعديله من تطبيق العميل مباشرة.
- قرار اعتماد الشبكة يتم من مسار إداري محمي.
- لا توجد بيانات اعتماد افتراضية لحساب المدير. أنشئ حساب المدير يدوياً من بيئة موثوقة بعد النشر، ولا تفتح إنشاء مدير عاماً عبر API.
- مسارات رفع الهوية والإيصالات، بوابات الدفع الفعلية، مزودي شحن الاتصالات، عمليات شراء الكروت الفعلية، وإدارة MikroTik تحتاج تكاملات موثقة ومفاتيح سرية وخدمات تشغيلية قبل الإنتاج.
- قاعدة SQLite مناسبة للبداية والاختبار. عند الانتقال للإنتاج متعدد المستخدمين، انقل قاعدة البيانات إلى PostgreSQL مع نسخ احتياطي ومراقبة.
- استخدم HTTPS، واضبط `BAQSHAT_SECRET` ثابتاً وسرياً، ولا تترك CORS مفتوحاً في الإنتاج.

## API المتاحة في النسخة الأساسية

- `GET /api/status`
- `POST /api/auth/register`
- `POST /api/auth/login`
- `GET /api/me`
- `GET /api/networks`
- `POST /api/network-requests`
- `GET /api/wallet`
- `GET /api/wallet/transactions`
- `GET /api/purchases`
- `GET /api/admin/network-requests`
- `POST /api/admin/network-requests/<id>/decision`
- `GET /api/owner/networks`
- `GET /api/admin/dashboard`

هذه نسخة تأسيسية قابلة للبناء والتوسعة، وليست اعتماداً نهائياً لاستقبال أموال حقيقية أو تشغيل بوابات دفع أو راوترات قبل استكمال واختبار التكاملات المذكورة.
