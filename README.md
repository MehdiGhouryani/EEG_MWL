# EEG_MWL | طبقه‌بندی بار ذهنی با EEG

طبقه‌بندی بار ذهنی کم و زیاد با سیگنال EEG روی دیتاست STEW، با استفاده از ویژگی‌های آماری و طیفی، انتخاب ویژگی و مدل‌های یادگیری ماشین. مقالهٔ مرجع: [Hasan et al., NCIM 2025](https://doi.org/10.1109/NCIM65934.2025.11159948).

## نتایج نهایی

| روش | Accuracy | F1 |
|---|---:|---:|
| شبکهٔ عصبی پایه، Nested CV | 77.08% | 77.46% |
| بهینه‌سازی اول، Nested CV | 78.54% | 79.19% |
| بهینه‌سازی دوم، Nested CV (مدل منتخب) | 81.25% | 82.28% |
| بهینه‌سازی دوم، Nested CV (Vote3) | 82.08% | 83.14% |
| بهینه‌سازی دوم، Holdout | **85.71%** | **85.71%** |

در Holdout، ۲۴ از ۲۸ رکورد آزمونِ ۱۴ نفر درست طبقه‌بندی شدند. در Nested CV، تقسیم افراد ۷-fold و ۵ تکرار است. این پروتکل‌ها متفاوت‌اند و نتایج اکتشافی روی همان مجموعهٔ STEW هستند. مقاله ۹۳٪ برای Gamma/NN گزارش کرده است، ولی پروتکل تقسیم آن کاملاً مشخص نیست.

[جزئیات نتایج واقعی و منبع اعداد](results/final/README.md) · [جدول کامل](results/final/summary.csv)

## اجرا

۱. دریافت پروژه:

```bash
git clone https://github.com/MehdiGhouryani/EEG_MWL.git
```

۲. [دیتاست STEW](https://ieee-dataport.org/open-access/stew-simultaneous-task-eeg-workload-dataset) را دریافت کنید و فایل ZIP را در `data/STEW/` بگذارید، یا ۹۶ فایل متنی استخراج‌شده را در یکی از مسیرهای `data/STEW/STEW Dataset/` یا `data/STEW/` قرار دهید.

۳. در MATLAB از ریشهٔ پروژه اجرا کنید:

```matlab
run_all
run_optimize(2);
```

اگر مرحلهٔ ۳ و ۴ قبلاً موفق اجرا شده‌اند و کش و فایل ویژگی‌ها موجودند، فقط `run_optimize(2)` کافی است. اجرای مجدد فایل‌های هم‌نام تولیدشده را جایگزین می‌کند؛ خلاصهٔ ثبت‌شدهٔ نهایی تغییر نمی‌کند.

**پیش‌نیازها:** MATLAB R2024b (نسخهٔ آزموده‌شده)، Signal Processing Toolbox، Statistics and Machine Learning Toolbox، Wavelet Toolbox. Git و اینترنت برای نصب خودکار EEGLAB در نخستین اجرا لازم‌اند. [راهنمای نصب و رفع خطا](docs/RUN_GUIDE.md).

## ساختار

| مسیر | محتوا |
|---|---|
| `run_all.m` | اجرای مراحل ۱ تا ۹ |
| `run_optimize.m` | دو مرحلهٔ بهینه‌سازی؛ نسخهٔ نهایی با ورودی ۲ |
| `step*.m` و `utils/` | مراحل پردازش و توابع مشترک |
| `data/STEW/` | دادهٔ خام محلی |
| `results/final/` | خلاصهٔ ثبت‌شدهٔ نتایج واقعی |
| `results/optimization_v2_asr0_eye050/` | خروجی اجرای نهایی، شامل summary و پیش‌بینی‌ها |
| `results/baseline/` | نتایج آرشیوی پیشین |
| `docs/` | روش پژوهش و مستندات فنی |

دادهٔ خام، کش MAT، EEGLAB و خروجی‌های حجیم در Git نگهداری نمی‌شوند.

## مستندات و اعتبارسنجی

- [وضعیت پروژه](docs/PROJECT_STATUS.md) · [راهنمای اجرا](docs/RUN_GUIDE.md) · [تغییرات](CHANGELOG.md)
- [مقاله و پروتکل](docs/REFERENCE_PAPER.md) · [روش بهینه‌سازی](docs/PAPER_PROTOCOL_REPRODUCTION.md)
- [آخرین تست موفق MATLAB و بهینه‌سازی](https://github.com/MehdiGhouryani/EEG_MWL/actions/runs/50352373518) (دادهٔ مصنوعی)

پژوهش‌های تشخیصی و SIFT/dDTF با مراحل ۱۰ تا ۱۶ برای استفادهٔ بعدی حفظ شده‌اند و جزو اجرای نهایی حاضر نیستند. جزئیات در [راهنمای اجرا](docs/RUN_GUIDE.md) و [یادداشت فنی](docs/SIFT_DDTF_IMPLEMENTATION_NOTES.md) موجود است.
