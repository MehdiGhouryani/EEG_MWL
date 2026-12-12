# وضعیت مهاجرت کد v7 و توسعه‌های بعدی

منبع مرجع: `EEG_MWL_Final.rar` → `EEG_MWL_Project_v7.zip`.

## مهاجرت
- 35 فایل MATLAB نسخه v7 وارد مخزن شده‌اند: 18 فایل در ریشه و 17 تابع در `utils/`.
- `run_all.m` مراحل 1 تا 9 را اجرا می‌کند؛ Steps10–11 تشخیصی‌اند.
- Step12 برای تحلیل حساسیت split اضافه شده است.
- Steps13–16 بعداً به مخزن اضافه شده‌اند: SIFT MVAR fit/validation، dDTF extraction، window feature generation و leakage-aware classification.
- `harness_run_v6.m`, `harness_summarize_v6.m`, `prepare_data.m`, `run_selftest.m` و `smoke_test_v7.m` نیز در مخزن هستند.
- فایل‌های اصلی نسخه v7 از توسعه‌های بعدی جدا نگه داشته شده‌اند؛ تغییرات هر مرحله در commit مستقل ثبت می‌شود.

## وضعیت کنونی
- Steps13–16 کدنویسی شده‌اند اما هنوز MATLAB/SIFT runtime validation نشده‌اند.
- Step16 از inner 7-fold univariate LDA/AUC برای Top-30 استفاده می‌کند و edge selection فقط روی outer-train انجام می‌شود.
- Step16 window-level و recording-level metrics را جداگانه گزارش می‌کند.
- SIFT preflight اکنون parameter-to-sample ratio و rank مؤثر داده را هشدار می‌دهد. با 14 کانال و پنجره 6s، MVAR بدون regularization ریسک جدی دارد.
- Accuracy جدیدی برای Steps13–16 ادعا نشده است.

## مواردی که عمداً در Git نیستند
- داده‌ی خام STEW.
- نصب EEGLAB و افزونه‌ها/SIFT.
- cacheهای MAT حجیم و خروجی‌های اجرایی محلی.

## تست و اجرا
MATLAB/Octave در محیط توسعه‌ی فعلی در دسترس نبودند؛ بنابراین تست‌های `step1_env_test`, `run_selftest`, `smoke_test_v7`, Step12 و Steps13–16 هنوز اجرا و تأیید نشده‌اند. وجود فایل‌ها جای runtime validation را نمی‌گیرد.

## گام بعدی
1. اجرای baseline self-test در MATLAB.
2. نصب/تأیید SIFT و اجرای Step13 روی subset کوچک.
3. ارزیابی parameter ratio، rank، whiteness، consistency و stability؛ مقایسه‌ی regularized MVAR در صورت نیاز.
4. تأیید Steps14–16 و سپس پیاده‌سازی outer 70/30.
5. گزارش paper-style و subject-independent جداگانه.