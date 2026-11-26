# إعداد رسالة تفعيل الحساب في Supabase

هذه الخطوات تُنفَّذ مرة واحدة من لوحة Supabase (مشروع yemtrip).
الإعدادات التي يتحقق منها التطبيق في الكود: تأكيد البريد مفعّل (`mailer_autoconfirm = false`).

## 1) تأكيد البريد (مفعّل حاليًا)
Authentication ← Sign In / Providers ← Email:
- **Confirm email**: يجب أن يكون مفعّلًا (هو مفعّل الآن).
- **Email OTP Expiration**: اجعله `3600` ثانية (ساعة واحدة)، لأن الرسالة تقول «الرابط صالح لمدة ساعة واحدة».
  إذا أردت مدة أخرى، غيّر السطر البرتقالي في `supabase/templates/confirm_signup.html` ليطابقها.

## 2) روابط الرجوع
Authentication ← URL Configuration:
- **Site URL**: `https://yemtrip.vercel.app`
- **Redirect URLs** يجب أن تحتوي على:
  - `https://yemtrip.vercel.app/**` (يشمل صفحة التفعيل `https://yemtrip.vercel.app/#/activated`)
  - `http://localhost:*/**` (للتجربة على جهازك)

## 3) قالب الرسالة
Authentication ← Emails ← Templates ← **Confirm signup**:
- **Subject (العنوان)**:
  `فعّل حسابك في YEMTRIP | Activate your YEMTRIP account`
- **Body (المحتوى)**: اضغط تبويب **Source** ثم امسح كل ما فيه، والصق كل محتوى الملف
  `supabase/templates/confirm_signup.html`، ثم **Save**.
- يمكنك مشاهدة الشكل من تبويب **Preview**.

## 4) SMTP مجاني عبر Gmail
البريد الافتراضي في Supabase يرسل فقط لأعضاء فريق المشروع، ولعدد قليل جدًا من الرسائل.

أ) أنشئ «كلمة مرور تطبيق» في Gmail:
1. افتح <https://myaccount.google.com/security> وفعّل **التحقق بخطوتين (2-Step Verification)** إن لم يكن مفعّلًا.
2. افتح <https://myaccount.google.com/apppasswords>، اكتب اسمًا مثل `YEMTRIP Supabase` ثم **Create**.
3. انسخ الرمز المكوّن من 16 حرفًا (بدون مسافات). لا تضعه في الكود ولا في git.

ب) في Supabase: Authentication ← Emails ← **SMTP Settings** ← فعّل **Enable custom SMTP**:
| الحقل | القيمة |
|---|---|
| Sender email | بريدك في Gmail (نفس الحساب) |
| Sender name | `YEMTRIP` |
| Host | `smtp.gmail.com` |
| Port | `587` |
| Username | بريدك في Gmail كاملًا |
| Password | كلمة مرور التطبيق (16 حرفًا) |
| Minimum interval between emails | `60` ثانية |

ثم **Save**.

> حد Gmail تقريبًا 500 رسالة في اليوم، وهذا يكفي للتجربة والمشروع. عند الإطلاق الكبير استخدم Brevo أو مزوّدًا آخر.

## 5) حد الإرسال بعد تفعيل SMTP
Authentication ← **Rate Limits**:
- **Rate limit for sending emails** (رسائل في الساعة للمشروع كله): بعد تفعيل SMTP اجعله مثلًا `30` أو أكثر.
  إذا بقي منخفضًا (مثل 2 في الساعة) ستفشل رسائل التسجيل وإعادة الإرسال برسالة «محاولات كثيرة».
- التطبيق نفسه يمنع إعادة الإرسال أكثر من مرة كل 60 ثانية.

## 6) تجربة سريعة
1. أنشئ حسابًا ببريد حقيقي من <https://yemtrip.vercel.app>.
2. يجب أن تصل رسالة بالتصميم الجديد (تحقق من الرسائل غير المرغوب فيها).
3. اضغط «تفعيل الحساب»، فتفتح صفحة «تم تفعيل حسابك بنجاح».
