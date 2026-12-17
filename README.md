# EEG Mental Workload Classification (STEW)

پروژه‌ی بازتولید مقاله‌ی NCIM 2025 و بررسی روش‌های افزایش دقت طبقه‌بندی بار ذهنی با سیگنال EEG و دیتاست STEW.

**مقاله‌ی مرجع:** Hasan et al. (2025), *A Comparative Analysis on Different Feature Extraction Techniques for EEG-based Mental Workload Classification* — [DOI](https://doi.org/10.1109/NCIM65934.2025.11159948).

## وضعیت فعلی

- مراحل MATLAB از Step1 تا Step16 در مخزن موجودند؛ Step13a یک آزمایش تشخیصی مستقل است.
- `run_all.m` مراحل 1 تا 9 را اجرا می‌کند؛ مراحل دیگر طبق راهنمای اجرا جداگانه‌اند.
- کدهای SIFT/MVAR/dDTF هنوز در MATLAB و SIFT 1.6 اجرای واقعی و اعتبارسنجی نشده‌اند؛ بنابراین Accuracy جدیدی برای آن‌ها ادعا نمی‌شود.
- بهترین نتایج آرشیوی نسخه‌ی پایه: A = **76.875%** با SVM و B = **75.000%** با LDA. این اعداد اجرای مجدد محسوب نمی‌شوند.

## شروع سریع

پیش‌نیازها، نصب EEGLAB/SIFT و جزئیات کامل در [راهنمای اجرا](docs/RUN_GUIDE.md) آمده است.

```matlab
prepare_data('C:\path\to\STEW Dataset.zip')
step1_env_test
run_selftest
smoke_test_v7
run_all
```

برای اجرای مراحل 13 تا 16، نصب SIFT 1.6 نیز لازم است.

## مستندات

- [وضعیت و اولویت‌های پروژه](docs/PROJECT_STATUS.md)
- [راهنمای اجرا](docs/RUN_GUIDE.md)
- [تحلیل مقاله‌ی مرجع](docs/REFERENCE_PAPER.md)
- [ممیزی نتایج خط پایه](docs/BASELINE_AUDIT.md)
- [ممیزی فنی و تست‌های خودکار](docs/IMPLEMENTATION_AUDIT.md)
- [بازسازی پروتکل ارزیابی مقاله](docs/PAPER_PROTOCOL_REPRODUCTION.md)
- [یادداشت فنی SIFT/MVAR/dDTF](docs/SIFT_DDTF_IMPLEMENTATION_NOTES.md)
- [نقشه‌ی راه آزمایش‌ها](docs/EXPERIMENT_ROADMAP.md)
- [مرور ادبیات](docs/LITERATURE_REVIEW.md)
- [تاریخچه‌ی تغییرات](CHANGELOG.md)

## ساختار مخزن

- ریشه: مراحل MATLAB و runnerهای اصلی
- `utils/`: توابع مشترک و مورد استفاده‌ی pipeline
- `tools/`: ممیزی خودکار مخزن
- `docs/`: مستندات علمی، فنی و اجرایی
- `results/baseline/`: نتایج آرشیوی خط پایه
- `data/STEW/`: محل محلی دیتاست خام؛ داده در Git نگهداری نمی‌شود
- `eeglab/`: محل نصب محلی EEGLAB؛ خود نرم‌افزار در Git نگهداری نمی‌شود

## کنترل کیفیت

- [Static audit](https://github.com/MehdiGhouryani/EEG_MWL/actions/workflows/static-audit.yml): قراردادهای مخزن.
- [MATLAB runtime](https://github.com/MehdiGhouryani/EEG_MWL/actions/workflows/matlab-runtime.yml): اجرای واقعی تست‌های پایه در MATLAB R2024b روی تغییرات کد؛ اجرای دستی با `integration=true` برای EEGLAB و داده مصنوعی. خروجی‌ها در Artifacts قرار می‌گیرند.
- داده واقعی STEW و اجرای SIFT هنوز جداگانه نیازمند آماده‌سازی و اعتبارسنجی هستند.
