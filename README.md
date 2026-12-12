# EEG Mental Workload Classification (STEW)

پروژه‌ی بازتولید مقاله‌ی NCIM 2025 و بررسی افزایش Accuracy در طبقه‌بندی بار ذهنی از EEG با دیتاست STEW.

**مقاله‌ی مرجع:** Hasan et al. (2025), *A Comparative Analysis on Different Feature Extraction Techniques for EEG-based Mental Workload Classification*. [DOI: 10.1109/NCIM65934.2025.11159948](https://doi.org/10.1109/NCIM65934.2025.11159948).

## وضعیت پروژه

- کد MATLAB نسخه v7 شامل 11 مرحله و توابع مشترک به مخزن منتقل شده است.
- `run_all.m` مراحل 1 تا 9 را اجرا می‌کند؛ مراحل 10 و 11 تشخیصی‌اند.
- Step12 تحلیل حساسیت پروتکل ارزیابی است. Step13a یک diagnostic pilot برای پیش‌بینی خارج از نمونه‌ی MVAR با Group Lasso ADMM است؛ Steps13–16 نیز برای SIFT MVAR fit/validation، dDTF، ویژگی‌های پنجره‌ای و طبقه‌بندی پیاده‌سازی شده‌اند. این کدها هنوز در MATLAB/SIFT اجرا و runtime-validated نشده‌اند؛ بنابراین هیچ Accuracy جدیدی به آن‌ها نسبت داده نمی‌شود.
- راهنمای اجرا: [docs/RUN_GUIDE.md](docs/RUN_GUIDE.md).
- وضعیت مهاجرت: [docs/MIGRATION_STATUS.md](docs/MIGRATION_STATUS.md).
- ممیزی مقاله: [docs/REFERENCE_PAPER.md](docs/REFERENCE_PAPER.md).
- ممیزی فنی کد: [docs/IMPLEMENTATION_AUDIT.md](docs/IMPLEMENTATION_AUDIT.md).
- برنامه‌ی افزایش Accuracy: [docs/EXPERIMENT_ROADMAP.md](docs/EXPERIMENT_ROADMAP.md).
- بازسازی پروتکل مقاله: [docs/PAPER_PROTOCOL_REPRODUCTION.md](docs/PAPER_PROTOCOL_REPRODUCTION.md).
- طرح dDTF/SIFT: [docs/SIFT_DDTF_IMPLEMENTATION_NOTES.md](docs/SIFT_DDTF_IMPLEMENTATION_NOTES.md).
- ممیزی ایستا: [docs/STATIC_AUDIT.md](docs/STATIC_AUDIT.md).
- یادداشت‌های ادبیات نسخه v7: [docs/LITERATURE_NOTES_V7.md](docs/LITERATURE_NOTES_V7.md).

**توجه:** فایل‌های کد منتقل شده‌اند، اما اجرای MATLAB در محیط توسعه‌ی فعلی ممکن نیست؛ بنابراین pipeline هنوز در این محیط runtime-validated نیست.

## خط پایه‌ی موجود (نتایج اجرای قبلی)

- STEW: 48 سوژه، 96 recording، 14 کانال، 128 Hz.
- بهترین نتیجه‌ی A: all + SVM = 76.875%.
- بهترین نتیجه‌ی B: all + LDA = 75.000%.
- میانگین subject-level روی پیکربندی‌ها: A=67.35% و B=64.82%.
- اختلاف B−A برابر −2.53 واحد درصد است (95% CI [−3.83, −1.26], p=0.000468).

این اعداد از CSV و logهای آرشیو قبلی‌اند و اجرای مجدد در محیط فعلی محسوب نمی‌شوند. جزئیات در `results/baseline/`.

## وضعیت بازتولید مقاله

- Steps13–14 کد MVAR/dDTF با پنجره‌ی 6s/4s را دارند؛ Step15 ویژگی‌های 37 پنجره را می‌سازد؛ Step16 چهار target مقاله/مقایسه را در سه track ارزیابی می‌کند.
- انتخاب اتصال در Step16 اکنون با inner 7-fold univariate LDA و AUC روی outer-train انجام می‌شود؛ test fold در انتخاب دخالت ندارد.
- خروجی Step16 معیارهای window-level، majority-vote recording-level و subject-level را جداگانه گزارش می‌کند؛ subject accuracy میانگین صحت recordingهای هر فرد است و پراکندگی بین افراد نیز ثبت می‌شود.
- هنوز 70/30 paper-style holdout و hyperparameter tuning کامل پیاده‌سازی نشده‌اند.
- SIFT parameter-to-sample ratio و rank deficiency ناشی از CAR از ریسک‌های جدی مدل MVAR هستند. Step13 اکنون پیش از order selection، بازه‌ی نامعتبر Vieira-Morf را رد می‌کند؛ برای 14 کانال و 6 ثانیه، max order تحت حد ratio≤1 برابر 3 است. هنوز runtime validation لازم است.

مسیر بعدی: اجرای MATLAB/SIFT، رفع خطاهای واقعی، بررسی MVAR feasibility، بازسازی 70/30، و مقایسه‌ی جداگانه‌ی paper-style و subject-independent.

## بررسی خودکار مخزن

GitHub Actions یک static contract audit را در هر push/PR اجرا می‌کند: [Static audit workflow](https://github.com/MehdiGhouryani/EEG_MWL/actions/workflows/static-audit.yml). این بررسی سازگاری فایل‌ها و قراردادهای داده را کنترل می‌کند و جای اجرای MATLAB/EEGLAB/SIFT را نمی‌گیرد.

## ساختار

- ریشه: مراحل MATLAB و runnerها.
- `utils/`: توابع مشترک.
- `docs/`: مقاله، ممیزی، راهنما و نقشه‌ی راه.
- `results/baseline/`: نتایج منتخب قبلی.
- `data/STEW/`: محل محلی داده‌ی خام (در Git نیست).
- `eeglab/`: محل محلی نصب EEGLAB (در Git نیست).

## اجرا

پیش‌نیازها و دستورهای کامل در [RUN_GUIDE.md](docs/RUN_GUIDE.md) هستند. پس از نصب MATLAB، toolboxها، EEGLAB و آماده‌سازی داده، ابتدا `step1_env_test`، سپس `run_selftest` و `smoke_test_v7` را اجرا کنید. برای مراحل 13–16، SIFT 1.6 نیز لازم است.
