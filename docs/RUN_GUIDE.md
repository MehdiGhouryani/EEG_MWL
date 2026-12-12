# راهنمای اجرای پروژه

## نیازمندی‌ها
- MATLAB با Statistics and Machine Learning Toolbox و Wavelet Toolbox.
- EEGLAB سازگار با نسخه‌ی MATLAB؛ مسیر آن در `utils/mwl_config.m` مشخص می‌شود.
- برای مراحل ICA: افزونه‌ی ICLabel و تابع `runica`.
- دیتاست STEW شامل 96 فایل متنی.

## آماده‌سازی داده
1. STEW را از [IEEE DataPort](https://ieee-dataport.org/open-access/stew-simultaneous-task-eeg-workload-dataset) دریافت کنید.
2. فایل‌های `sub01_lo.txt` تا `sub48_hi.txt` را در `data/STEW/` قرار دهید.
3. EEGLAB را در `eeglab/` قرار دهید یا به MATLAB path اضافه کنید.
4. `utils/mwl_config.m` را برای مسیرهای محلی بررسی کنید.

## اجرای pipeline پایه
در MATLAB، Current Folder را روی ریشه‌ی مخزن قرار دهید:

```matlab
step1_env_test
step2_load_STEW
step3_preprocess
step4_features
step5_classify
step6_report
```

برای اجرای مراحل پایه به همراه کنترل‌های ICA و confound:

```matlab
run_all
```

مراحل 10 و 11 (پروفایل IC و blink-free) تحلیل‌های اختیاری‌اند و جداگانه اجرا می‌شوند.

## خروجی‌ها
نتایج و cache در پوشه‌های محلی `results/` و `cache/` ساخته می‌شوند و به‌دلیل حجم بالا در Git ذخیره نمی‌شوند. CSVهای baseline ثبت‌شده در `results/baseline/` فقط خروجی‌های خلاصه‌ی اجرای قبلی‌اند.

## بازتولیدپذیری
پیش از اجرای مجدد، نسخه‌ی MATLAB، EEGLAB، ICLabel، seed، تنظیمات preprocessing و مسیر دیتاست را ثبت کنید. نتایج این مخزن در این محیط مجدداً با MATLAB اجرا نشده‌اند.
