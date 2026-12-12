# EEG Mental Workload Classification (STEW)

پروژه‌ی بازتولید مقاله‌ی NCIM 2025 و بهبود طبقه‌بندی بار ذهنی از سیگنال EEG با دیتاست STEW.

**هدف مرجع:** رسیدن به بهترین Accuracy گزارش‌شده در مقاله (93%) از مسیر بازتولید علمی؛ بدون data leakage یا دست‌کاری پروتکل ارزیابی.

## وضعیت مهاجرت

**Phase 1 — Research baseline and code migration in progress**

تحلیل مقاله، ممیزی نتایج و نقشه‌ی راه منتقل شده‌اند. مهاجرت کد v7 آغاز شده و هسته‌ی تنظیمات، استخراج ویژگی، طبقه‌بندی و تقسیم subject-wise در ریشه و `utils/` قرار گرفته‌اند؛ سایر مراحل و توابع هنوز در حال انتقال‌اند. تا تکمیل مهاجرت، `run_all` هنوز یک pipeline قابل اجرا در این مخزن نیست. وضعیت دقیق در [MIGRATION_STATUS](docs/MIGRATION_STATUS.md).

## وضعیت علمی فعلی

- دیتاست قبلی: STEW، 48 شرکت‌کننده، 14 کانال، 128 Hz، 96 ضبط (دو وضعیت lo/hi برای هر سوژه).
- بهترین نتیجه‌ی ثبت‌شده‌ی A: all + SVM = 76.875%.
- بهترین نتیجه‌ی ثبت‌شده‌ی B: all + LDA = 75.000%.
- میانگین 49 ترکیب A برابر 67.35% است؛ این میانگین با بهترین Accuracy مقاله (93%) مقایسه‌ی هم‌نوع نیست.
- ارزیابی فعلی نسخه‌ی قبلی subject-wise بوده است.
- dDTF در نسخه‌ی قبلی پیاده‌سازی نشده؛ این مهم‌ترین شکاف روش‌شناختی نسبت به مقاله است.

جزئیات: [ممیزی خط پایه](docs/BASELINE_AUDIT.md)، [تحلیل مقاله](docs/REFERENCE_PAPER.md)، [نقشه‌ی راه](docs/EXPERIMENT_ROADMAP.md).

## ساختار فعلی مخزن

- `docs/`: تحلیل مقاله، ممیزی، نقشه‌ی راه، ادبیات و راهنمای اجرا.
- `results/baseline/`: خلاصه‌ی نتایج قبلی.
- `data/STEW/`: محل قرارگیری محلی دیتاست (داده‌ی خام در Git نیست).
- `eeglab/`: محل نصب محلی EEGLAB (نصب در Git نیست).

## اصول توسعه

1. نتایج paper-style و subject-independent جداگانه گزارش شوند.
2. انتخاب ویژگی، نرمال‌سازی و tuning فقط در train fold انجام شود.
3. همه‌ی پنجره‌ها/ضبط‌های یک سوژه در یک fold بمانند، مگر در track بازتولید مقاله که جدا و صریحاً برچسب‌گذاری می‌شود.
4. هر افزایش دقت باید با seed، split، feature set، model و metric ثبت شود.
5. داده‌ی خام، cache، فایل‌های MAT و لاگ‌های حجیم در Git commit نمی‌شوند.

## مقاله‌ی مرجع

Hasan et al. (2025), *A Comparative Analysis on Different Feature Extraction Techniques for EEG-based Mental Workload Classification*, NCIM 2025. [DOI: 10.1109/NCIM65934.2025.11159948](https://doi.org/10.1109/NCIM65934.2025.11159948).
