# وضعیت مهاجرت کد v7

منبع مرجع: `EEG_MWL_Final.rar` → `8_code_package_original/EEG_MWL_Project_v7.zip`.

## انجام‌شده
- استخراج و فهرست‌برداری از بسته v7.
- مقایسه‌ی ساختار `6_code/` با ZIP مرجع؛ ZIP شامل CHANGELOG و چک‌لیست/اسناد Harness اضافه است. README و RUN_GUIDE دو نسخه متفاوت دارند.
- انتقال به ریشه‌ی مخزن: `setup_project.m`، `run_all.m`، `step4_features.m`، `step5_classify.m`.
- انتقال به `utils/`: `mwl_config.m`، `mwl_make_folds.m`، `mwl_features.m`، `mwl_train_predict.m`.
- مستندات پژوهشی و baseline در `docs/` و `results/baseline/` ثبت شده‌اند.

## باقی‌مانده
- مراحل 1–3 و 6–11.
- توابع مشترک باقی‌مانده در `utils/`.
- CHANGELOG، PROJECT_CHECKLIST_FIXED و اسناد Harness.
- placeholderهای مسیر داده و EEGLAB.
- انتقال RUN_GUIDE نسخه v7 با تطبیق با راهنمای جدید.

## وضعیت اجرا
MATLAB و Octave در محیط اجرایی فعلی نصب نیستند؛ بنابراین هنوز هیچ اجرای مجددی از MATLAB انجام نشده است. تا وقتی تمام فایل‌های وابسته منتقل و self-test اجرا نشده، مخزن را نباید runnable اعلام کرد.

## اصل مهاجرت
کد v7 ابتدا بدون تغییر رفتار علمی منتقل می‌شود تا baseline حفظ شود. اصلاحات الگوریتمی و تطبیق مقاله باید در commitهای جداگانه، همراه با تست و ثبت تغییرات، انجام شوند.
