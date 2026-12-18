# EEG_MWL | طبقه‌بندی بار ذهنی با EEG

این پروژه روی دیتاست STEW اثر حذف مؤلفه‌های چشمی را در طبقه‌بندی بار ذهنی بررسی می‌کند. [مقالهٔ مرجع Hasan و همکاران](https://doi.org/10.1109/NCIM65934.2025.11159948)

## اجرای محلی با MATLAB

۱. با Git پروژه را دریافت کنید. مسیر کوتاهی مانند `C:\EEG_MWL` مناسب است.

```bash
git clone https://github.com/MehdiGhouryani/EEG_MWL.git
```

۲. [فایل ZIP دیتاست STEW از IEEE DataPort](https://ieee-dataport.org/open-access/stew-simultaneous-task-eeg-workload-dataset) را بدون استخراج در پوشهٔ زیر بگذارید. نام فایل مهم نیست. فقط یک ZIP در پوشه باشد.

```text
EEG_MWL/
  data/STEW/
    README.md
    STEW Dataset.zip
  run_all.m
```

۳. در MATLAB پوشهٔ حاوی `run_all.m` را به عنوان Current Folder انتخاب و اجرا کنید.

```matlab
run_all
```

**پیش‌نیازها** — MATLAB R2021a به بالا (نسخهٔ آزموده‌شده R2024b)، Signal Processing Toolbox، Statistics and Machine Learning Toolbox و Wavelet Toolbox. برای نصب خودکار EEGLAB در اولین اجرا، Git باید از داخل MATLAB در دسترس باشد و به اینترنت دسترسی داشته باشید. نیازی به افزودن دستی زیرپوشه‌ها به Path نیست.

اگر ZIP را استخراج کرده‌اید، ۹۶ فایل متنی را در `data/STEW/STEW Dataset/` یا مستقیماً در `data/STEW/` نگه دارید. فقط یکی از دو پوشه باید حاوی رکوردها باشد. در حضور حتی بخشی از فایل‌های خام، ZIP خودکار جایگزین آن‌ها نمی‌شود. برای جایگزینی از ZIP، ابتدا `prepare_data` و سپس `run_all` را اجرا کنید.

## خروجی اجرای پایه

مراحل ۱ تا ۹ شامل بررسی محیط و داده، پیش‌پردازش، استخراج ویژگی، طبقه‌بندی، گزارش و کنترل‌هاست. بررسی داده پیش از آزمون محیط انجام می‌شود. SIFT برای این اجرا لازم نیست.

| مسیر | کاربرد |
|---|---|
| `results/summary_asr0_eye050.txt` | خلاصهٔ مرحلهٔ ۶ |
| `results/results_all_asr0_eye050.csv` | معیارهای مدل‌ها و تعداد تکرار معتبر (NValid) |
| `results/control_ica1hz_asr0_eye050.csv` | مقایسهٔ A، B و C در مرحلهٔ ۹ |
| `results/figures/` و `results/logs/` | نمودارها و گزارش اجرا |
| `results/baseline/` | آرشیو اجرای قبلی |

پایان مرحلهٔ ۹ را با پیام `[run_all] finished` بررسی کنید. اگر `partial configs` بیشتر از صفر بود، ردیف‌های دارای `NValid < 5` و هشدارهای مرحلهٔ ۵ را بررسی کنید. اجرای مجدد خروجی‌های هم‌نام را جایگزین می‌کند و از کش معتبر مرحلهٔ ۳ استفاده می‌کند.

## آزمایش بهینه‌سازی با ویژگی‌های موجود

پس از مرحلهٔ ۴، در ریشهٔ پروژه `run_optimize` را اجرا کنید. برنامه فایل `results/features_asr0_eye050.mat` را می‌خواند و به اجرای مجدد ICA یا نصب SIFT نیاز ندارد. خروجی در `results/optimization_asr0_eye050/summary.csv` است. برای مقایسه با شبکهٔ عصبی پایه، ردیف **nested / selected** و تغییر دقت `DeltaPP` را بخوانید. [روش و تفسیر نتایج](docs/PAPER_PROTOCOL_REPRODUCTION.md#optimization)

## راهنما و پژوهش

- [راهنمای اجرا و رفع خطا](docs/RUN_GUIDE.md) · [وضعیت پروژه](docs/PROJECT_STATUS.md) · [تغییرات](CHANGELOG.md)
- [تحلیل مقاله](docs/REFERENCE_PAPER.md) · [مرور ادبیات](docs/LITERATURE_REVIEW.md) · [نقشهٔ آزمایش‌ها](docs/EXPERIMENT_ROADMAP.md)
- [نتایج آرشیوی](docs/BASELINE_AUDIT.md) · [ممیزی فنی](docs/IMPLEMENTATION_AUDIT.md)
- [پروتکل مقاله](docs/PAPER_PROTOCOL_REPRODUCTION.md) · [آزمایش‌های جداگانهٔ SIFT و dDTF](docs/SIFT_DDTF_IMPLEMENTATION_NOTES.md)

[آزمون‌های GitHub Actions](https://github.com/MehdiGhouryani/EEG_MWL/actions) از دادهٔ مصنوعی استفاده می‌کنند. مراحل ۱۰ تا ۱۶ جداگانه‌اند و اعتبارسنجی مسیر SIFT روی دادهٔ واقعی باقی است.
