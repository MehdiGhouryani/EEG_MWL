# EEG Mental Workload Classification (STEW)

پروژه‌ی MATLAB برای بازتولید و توسعه‌ی طبقه‌بندی بار ذهنی (Mental Workload) از سیگنال EEG با دیتاست STEW.

**هدف اصلی:** بازتولید علمی مقاله‌ی مرجع NCIM 2025 و رسیدن به عملکرد گزارش‌شده‌ی آن (بالاترین Accuracy برابر 93%)؛ سپس بهبود روش با حفظ ارزیابی معتبر و بدون نشت اطلاعات.

> **قاعده‌ی ارزیابی:** نتایج paper-style و subject-independent باید جداگانه گزارش شوند. عدد 93% مقاله تا وقتی پروتکل تقسیم داده و انتخاب ویژگی دقیقاً بازسازی نشده، معیار مقایسه‌ی مستقیم با ارزیابی subject-wise پروژه نیست.

## وضعیت فعلی

- دیتاست: STEW، 48 شرکت‌کننده، 14 کانال، 128 Hz، دو وضعیت `lo` و `hi`، در مجموع 96 ضبط.
- نسخه‌ی پایه‌ی پروژه: پیش‌پردازش FIR 0.5–45 Hz و CAR؛ مقایسه‌ی داده با مؤلفه‌های چشم باقی‌مانده (A) و حذف مؤلفه‌های Eye با ICA/ICLabel (B).
- ویژگی‌های پایه: DWT/db4 چهارسطحی، 11 ویژگی در هر باند/کانال؛ 770 ویژگی برای هر ضبط.
- ارزیابی فعلی: 7-fold subject-wise CV، پنج تکرار؛ دو ضبط هر سوژه همیشه در یک fold می‌مانند.
- بهترین نتیجه‌ی ثبت‌شده‌ی A: `all + SVM = 76.875%`؛ بهترین B: `all + LDA = 75.000%`.
- میانگین همه‌ی 49 ترکیب A برابر 67.35% است؛ این میانگین با بهترین Accuracy مقاله (93%) مقایسه‌ی هم‌نوع نیست.
- dDTF هنوز در کد فعلی پیاده‌سازی نشده است؛ این مهم‌ترین بلوک مفقود برای بازتولید کامل مقاله است.

جزئیات و شواهد: [ممیزی خط پایه](docs/BASELINE_AUDIT.md)، [تحلیل مقاله](docs/REFERENCE_PAPER.md)، [نقشه‌ی راه](docs/EXPERIMENT_ROADMAP.md).

## شروع سریع

1. MATLAB را باز کنید و Current Folder را روی ریشه‌ی همین مخزن بگذارید.
2. دیتاست STEW را از [IEEE DataPort](https://ieee-dataport.org/open-access/stew-simultaneous-task-eeg-workload-dataset) دریافت کنید و 96 فایل `subXX_lo.txt` و `subXX_hi.txt` را در `data/STEW/` قرار دهید.
3. EEGLAB و افزونه‌های موردنیاز را نصب کنید؛ مسیر EEGLAB باید در `eeglab/` یا MATLAB path باشد.
4. راهنمای کامل نصب و اجرا: [docs/RUN_GUIDE.md](docs/RUN_GUIDE.md).
5. اجرای مراحل پایه:

```matlab
step1_env_test
step2_load_STEW
step3_preprocess
step4_features
step5_classify
step6_report
```

یا اجرای مراحل پایه و کنترل‌ها:

```matlab
run_all
```

`step10_ic_profiles` و `step11_blinkfree` ابزارهای تشخیصی اختیاری هستند و در `run_all` اجرا نمی‌شوند.

## ساختار مخزن

```text
.
├── README.md
├── run_all.m, setup_project.m, prepare_data.m
├── step1_*.m ... step11_*.m
├── harness_*.m, run_selftest.m, smoke_test_v7.m
├── utils/                  # توابع مشترک
├── data/STEW/              # فایل‌های دیتاست (در Git ذخیره نمی‌شوند)
├── eeglab/                 # نصب محلی EEGLAB (در Git ذخیره نمی‌شود)
├── docs/                   # مقاله، ممیزی، نقشه‌ی راه، ادبیات و راهنمای اجرا
└── results/baseline/        # خروجی‌های خلاصه و نسخه‌دار خط پایه
```

## اصول توسعه

- انتخاب ویژگی، نرمال‌سازی و تنظیم ابرپارامترها فقط داخل داده‌ی آموزش هر fold انجام شوند.
- تقسیم subject-wise برای سنجش تعمیم به افراد دیده‌نشده حفظ شود.
- پروتکل مقاله نیز جداگانه و با تمام فرض‌ها و ابهام‌هایش بازسازی شود؛ نتایج این دو پروتکل با هم مخلوط نشوند.
- هیچ افزایش دقتی بدون ثبت seed، split، feature set، model، metric و نسخه‌ی کد پذیرفته نیست.
- داده‌ی خام، cache، فایل‌های `.mat` و لاگ‌های حجیم در Git commit نمی‌شوند.

## مرجع اصلی

Hasan et al. (2025), *A Comparative Analysis on Different Feature Extraction Techniques for EEG-based Mental Workload Classification*, NCIM 2025. [DOI: 10.1109/NCIM65934.2025.11159948](https://doi.org/10.1109/NCIM65934.2025.11159948).
