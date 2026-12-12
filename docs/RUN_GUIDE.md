# راهنمای اجرای EEG_MWL

## پیش‌نیازها
- MATLAB R2021a یا جدیدتر؛ نسخه‌ی استفاده‌شده در اجرای قبلی R2024b گزارش شده است.
- Signal Processing Toolbox، Statistics and Machine Learning Toolbox، Wavelet Toolbox.
- EEGLAB با ICLabel و DIPFIT؛ SIFT 1.6 برای Steps13–14 و استخراج dDTF.
- دیتاست STEW از صفحه‌ی رسمی IEEE DataPort: https://ieee-dataport.org/open-access/stew-simultaneous-task-eeg-workload-dataset

## آماده‌سازی
1. مخزن را clone یا ZIP آن را دانلود کنید.
2. EEGLAB را در پوشه‌ی `eeglab/` قرار دهید یا در MATLAB path اضافه کنید.
3. فایل ZIP دیتاست را آماده کنید:
   ```matlab
   prepare_data('C:\path\to\STEW Dataset.zip')
   ```
4. MATLAB Current Folder را روی ریشه‌ی پروژه بگذارید.

## تست اولیه
```matlab
step1_env_test
run_selftest
smoke_test_v7
```
`run_selftest` فقط داده‌ی مصنوعی می‌سازد و نتایج علمی تولید نمی‌کند؛ داده‌های واقعی را در `results/` تغییر نمی‌دهد.

## اجرای داده‌ی واقعی
```matlab
step2_load_STEW
step3_preprocess
step4_features
step5_classify
step6_report
step7_controls
step8_confound
step9_ica1hz
```
یا پس از موفقیت تست‌ها:
```matlab
run_all
```

Step3 برای هر recording cache می‌سازد و در اجرای مجدد recordingهای cache شده را رد می‌کند. پیش از تغییر تنظیمات، tag و پوشه‌ی نتایج را کنترل کنید.

## تحلیل‌های تشخیصی و پروتکل
```matlab
step10_ic_profiles
step11_blinkfree
step12_protocol_sensitivity
step13_mvar_fit_validate
step14_dDTF_extract
step15_connectivity_features
step16_paper_classify
```
Step10 و Step11 تحلیل‌های اختیاری قبلی‌اند. Step12 اثر split تصادفی recording-level را با split subject-level مقایسه می‌کند تا روشن شود بخشی از فاصله‌ی Accuracy با مقاله می‌تواند ناشی از unit-of-split باشد. Step12 بازتولید دقیق مقاله نیست؛ تفسیر 70/30 و 7-fold در مقاله مبهم است و trackها جداگانه گزارش می‌شوند. Steps13–16 به SIFT 1.6 نیاز دارند و هنوز در MATLAB runtime تأیید نشده‌اند. Step13 قبل از fit، هشدار نسبت تعداد پارامتر به داده و rank کانال‌ها را ثبت می‌کند. برای Vieira-Morf، کنترل پیش از order selection انجام می‌شود: بازه‌ی پیش‌فرض 1–20 به‌علت ratio بالاتر از 1 در max order رد می‌شود و هیچ candidate نامعتبر برازش نمی‌شود. برای محدودکردن جست‌وجو به p≤3 (ratio≤1) پیش از اجرا بنویسید: `setenv('MWL_SIFT_MORDER_MAX','3')`. این مقدار فقط حد سخت SIFT (ratio≤1) را رعایت می‌کند، نه توصیه‌ی کیفیت آن را: p=3 نسبت≈0.766 دارد، یعنی حدود 7.7 برابر حد توصیه‌شده‌ی 0.1. بنابراین اجرای Vieira-Morf با p≤3 صرفاً smoke/sensitivity است و نباید به‌عنوان مدل تأییدشده گزارش شود. برای مسیر regularized می‌توانید `setenv('MWL_SIFT_ALGORITHM','Group Lasso (ADMM)')` را انتخاب کنید. برای smoke test ابتدا فقط دو subject را پردازش کنید تا API، cache و خروجی‌های SIFT بررسی شوند:
```matlab
setenv('MWL_SIFT_SUBJECTS','1,2')
setenv('MWL_SIFT_MORDER_MAX','3') % for unregularized Vieira-Morf
step13_mvar_fit_validate
step14_dDTF_extract
step15_connectivity_features
```
این اجرا tag و cache جداگانه‌ی `smoke_s1-2` می‌سازد؛ Step16 عمداً اجرای subset را رد می‌کند. برای اجرای کامل با Vieira-Morf، subset را پاک کنید اما max order=3 را نگه دارید؛ بازه‌ی پیش‌فرض 1–20 عمداً پیش از order selection رد می‌شود:
```matlab
setenv('MWL_SIFT_SUBJECTS','')
setenv('MWL_SIFT_MORDER_MAX','3')
setenv('MWL_SIFT_ALGORITHM','') % Vieira-Morf default
```
اگر مسیر regularized را برای کل cohort انتخاب می‌کنید، الگوریتم و max order را صریحاً تعیین کنید و tag/cache آن را مستقل نگه دارید. برای smoke مقایسه‌ای Group Lasso ADMM (که در سورس SIFT برای سیستم‌های underdetermined معرفی شده) پیش از اجرای مراحل SIFT بنویسید: `setenv('MWL_SIFT_ALGORITHM','Group Lasso (ADMM)')` و همان subset را اجرا کنید؛ این انتخاب cache جدا با tag متفاوت می‌سازد و مسیر بازتولید دقیق مقاله محسوب نمی‌شود. Step13 پارامترهای قابل مشاهده‌ی ADMM یعنی lambda/rho/alpha را در `mwlSiftInfo.regularization` ذخیره می‌کند. اگر lambda خالی باشد، SIFT برای هر پنجره از heuristic داخلی `0.1*lambda_max` استفاده می‌کند؛ مقدار عددی realized هر پنجره از طریق `MODEL.lambda` بازگردانده نمی‌شود و این محدودیت در metadata ثبت می‌شود. برای گزارش دقیق‌تر lambda باید مقدار صریح تعیین شود یا تابع solver برای ثبت مقدار داخلی instrument شود. diagnostics باید در خروجی واقعی بررسی شوند. همچنین AIC داخلی SIFT تعداد پارامترها را به‌صورت dense `M^2*p` محاسبه می‌کند و برای Group Lasso با Sparsity اصلاح نمی‌شود؛ بنابراین Order انتخاب‌شده در ADMM فقط exploratory است و نباید بدون اعتبارسنجی پیش‌بینی خارج از نمونه به‌عنوان Order نهایی پذیرفته شود. جست‌وجوی ADMM بدون downdate می‌تواند پرهزینه باشد؛ برای smoke test بازه‌ی Order را کوچک نگه دارید. با 14 کانال، CAR می‌تواند rank را به 13 کاهش دهد و پنجره‌ی 6 ثانیه‌ای برای VAR بدون regularization محدودیت جدی دارد. اگر حتی یکی از 37 پنجره ناپایدار باشد، Step13 آن recording را fail می‌کند و Step14 متوقف می‌شود. تا بررسی هشدارهای parameter ratio و rank، خروجی dDTF را نتیجه‌ی علمی معتبر فرض نکنید.

یا برای Step10 و Step11:
```matlab
harness_run_v6
```
توجه: `harness_summarize_v6` به فایل‌های MAT و CSV خروجی مراحل قبلی، از جمله ic_profiles، نیاز دارد. این فایل‌های حجیم در Git نگهداری نمی‌شوند.

## خروجی‌ها
- `results/metadata_STEW.csv`
- `results/preproc_summary_<tag>.csv`
- `results/features_<tag>.mat`
- `results/results_all_<tag>.csv`
- `results/predictions_<tag>.mat`
- `results/summary_<tag>.txt`
- `results/subject_test_<tag>.csv`
- `results/protocol_sensitivity_<tag>.csv` و فایل raw متناظر
- `results/sift_mvar_index_<siftTag>.csv` و cache مدل‌های SIFT
- `results/dDTF_index_<siftTag>.csv` و cache ماتریس‌های dDTF
- `results/connectivity_features_index_<siftTag>.csv` و cache ویژگی‌های پنجره‌ای
- `results/paper_connectivity_summary_<siftTag>.csv`، نتایج raw و فایل edge selection؛ معیارهای window-level، recording-level و subject-level جدا هستند

- `results/logs/` و `results/figures/`

## نکات علمی
- در Step16، سه track جدا اجرا می‌شوند: window-random (diagnostic)، recording-grouped و subject-grouped.
- انتخاب Top-30 در هر outer train fold با inner 7-fold univariate LDA/AUC انجام می‌شود؛ test fold وارد انتخاب ویژگی نمی‌شود.
- Accuracy پنجره‌ای، recording-level پس از majority vote و subject-level جداگانه ذخیره می‌شوند. Subject accuracy میانگین درست‌بودن دو recording هر subject است؛ پراکندگی بین subjectها نیز در خروجی ثبت می‌شود.
- هر دو recording هر سوژه باید در track subject-grouped در یک fold قرار گیرند؛ این اصل در Step16 رعایت شده است.
- انتخاب Top-K در Step5 فقط روی train fold انجام می‌شود.
- Step5 هفت مدل × هفت مجموعه‌ی ویژگی را می‌آزماید؛ بهترین Accuracy انتخاب‌شده از میان چندین پیکربندی، برآورد نهایی unbiased نیست. برای گزارش نهایی از nested CV یا test مستقل استفاده کنید.
- نتایج paper-style و subject-wise را جداگانه گزارش کنید.
