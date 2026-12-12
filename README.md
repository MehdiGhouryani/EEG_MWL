# EEG Mental Workload Classification (STEW)

پروژه‌ی بازتولید مقاله‌ی NCIM 2025 و بررسی افزایش Accuracy در طبقه‌بندی بار ذهنی از EEG با دیتاست STEW.

**مقاله‌ی مرجع:** Hasan et al. (2025), *A Comparative Analysis on Different Feature Extraction Techniques for EEG-based Mental Workload Classification*. [DOI: 10.1109/NCIM65934.2025.11159948](https://doi.org/10.1109/NCIM65934.2025.11159948).

## وضعیت پروژه

- کد MATLAB نسخه v7 شامل 11 مرحله و توابع مشترک به مخزن منتقل شده است.
- `run_all.m` مراحل 1 تا 9 را اجرا می‌کند؛ مراحل 10 و 11 تشخیصی‌اند.
- Step12 جدید، حساسیت نتایج به split recording-level در برابر subject-level را بررسی می‌کند و اختیاری است. کد مراحل 13 تا 16 برای SIFT MVAR fit/validation، dDTF extraction، ویژگی‌های پنجره‌ای و طبقه‌بندی با انتخاب Top-30 درون train fold اضافه شده، اما هنوز در MATLAB اجرا و تأیید نشده است.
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

## شکاف اصلی با مقاله

مقاله 93% را گزارش می‌کند و dDTF/Connectivity با انتخاب 30 اتصال برتر در هر باند یکی از اجزای مهم روش آن است. نسخه‌ی فعلی dDTF/SIFT را پیاده‌سازی نکرده است. مسیر بعدی:
1. تست و تثبیت نسخه v7.
2. بازسازی Statistical + PSD و مدل NN در Gamma.
3. پیاده‌سازی dDTF با SIFT و انتخاب Top-30 در هر باند.
4. nested feature/model selection.
5. گزارش جداگانه‌ی paper-style و subject-independent؛ بدون نشت اطلاعات.

## ساختار

- ریشه: مراحل MATLAB و runnerها.
- `utils/`: توابع مشترک.
- `docs/`: مقاله، ممیزی، راهنما و نقشه‌ی راه.
- `results/baseline/`: نتایج منتخب قبلی.
- `data/STEW/`: محل محلی داده‌ی خام (در Git نیست).
- `eeglab/`: محل محلی نصب EEGLAB (در Git نیست).

## اجرا

پیش‌نیازها و دستورهای کامل در [RUN_GUIDE.md](docs/RUN_GUIDE.md) هستند. پس از نصب MATLAB، toolboxها، EEGLAB و آماده‌سازی داده، ابتدا `step1_env_test`، سپس `run_selftest`، `smoke_test_v7` را اجرا کنید.
