# وضعیت مهاجرت کد v7

منبع مرجع: `EEG_MWL_Final.rar` → `8_code_package_original/EEG_MWL_Project_v7.zip`.

## مهاجرت کد
- هر 35 فایل ZIP مرجع در مخزن وارد شده‌اند: 18 فایل MATLAB در ریشه و 17 تابع در `utils/`.
- مراحل اصلی 1 تا 9 از طریق `run_all.m` اجرا می‌شوند.
- مراحل 10 و 11 تشخیصی‌اند و جدا از `run_all.m` اجرا می‌شوند.
- Step12 جدید برای سنجش حساسیت به نوع split اضافه شده است؛ بخشی از نسخه‌ی اصلی v7 نیست. 6s/4s در مقاله پارامترهای sliding-window MVAR در SIFT هستند؛ Steps13–16 (MVAR fit/validation، dDTF extraction، ساخت ویژگی‌های پنجره‌ای و طبقه‌بندی) به‌صورت کد اضافه شده‌اند، اما هنوز runtime-validated نیستند.
- `harness_run_v6.m` و `harness_summarize_v6.m` نیز منتقل شده‌اند.
- `prepare_data.m`, `run_selftest.m`, و `smoke_test_v7.m` در مخزن هستند.
- فایل‌های اصلی موجود در ZIP با نسخه‌ی مرجع همسان‌سازی شده‌اند؛ اصلاحات بعدی باید در commitهای جداگانه انجام شوند.

## مستندات و شواهد نتایج
- راهنمای اجرا: [RUN_GUIDE](RUN_GUIDE.md).
- ممیزی مقاله: [REFERENCE_PAPER](REFERENCE_PAPER.md).
- ممیزی پیاده‌سازی: [IMPLEMENTATION_AUDIT](IMPLEMENTATION_AUDIT.md).
- طرح dDTF/SIFT: [SIFT_DDTF_IMPLEMENTATION_NOTES](SIFT_DDTF_IMPLEMENTATION_NOTES.md).
- بازسازی پروتکل: [PAPER_PROTOCOL_REPRODUCTION](PAPER_PROTOCOL_REPRODUCTION.md).
- خط پایه و شواهد عددی: `results/baseline/`.
- وضعیت کلی و محدودیت‌ها: [PROJECT_STATUS](PROJECT_STATUS.md).

## مواردی که عمداً وارد Git نشده‌اند
- دیتاست خام STEW.
- نصب EEGLAB و افزونه‌های آن.
- cacheهای preprocessing و فایل‌های MAT حجیم.
- فایل‌های MAT مورد نیاز برای اجرای مجدد harness.

## وضعیت اجرا
MATLAB و Octave در محیط توسعه‌ی فعلی نصب نیستند؛ بنابراین مهاجرت فایل‌ها انجام شده اما اجرای مجدد MATLAB، `step1_env_test`، `run_selftest`، `smoke_test_v7`، Step12 و Steps13–16 هنوز تأیید نشده‌اند. تا اجرای موفق تست‌ها، مخزن را نباید به‌عنوان pipeline اجراشده و تأییدشده معرفی کرد.

## گام بعدی
1. اجرای smoke/self-test روی MATLAB و رفع خطاهای واقعی.
2. اجرای Step12 برای بررسی recording-level در برابر subject-level split؛ سپس تست Steps13–16 با SIFT 1.6.
3. تثبیت baseline و افزودن تست‌های regression.
4. پیاده‌سازی Statistical + PSD و سپس dDTF/SIFT مطابق مقاله.
5. ارزیابی paper-style و subject-independent به‌صورت دو track مجزا.
