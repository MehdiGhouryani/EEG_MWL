# راهنمای اجرای EEG_MWL

## پیش‌نیازها
- MATLAB R2021a یا جدیدتر؛ نسخه‌ی استفاده‌شده در اجرای قبلی R2024b گزارش شده است.
- Signal Processing Toolbox، Statistics and Machine Learning Toolbox، Wavelet Toolbox.
- EEGLAB با ICLabel و DIPFIT؛ SIFT 1.6 برای پیاده‌سازی dDTF در فاز بعدی.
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
test_window_segmentation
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
Step10 و Step11 تحلیل‌های اختیاری قبلی‌اند. Step12 اثر split تصادفی recording-level را با split subject-level مقایسه می‌کند تا روشن شود بخشی از فاصله‌ی Accuracy با مقاله می‌تواند ناشی از unit-of-split باشد. Step12 بازتولید دقیق مقاله نیست؛ تفسیر 70/30 و 7-fold در مقاله مبهم است و trackها جداگانه گزارش می‌شوند. مراحل 13 تا 16، برازش/اعتبارسنجی MVAR، استخراج dDTF، ساخت ویژگی‌های پنجره‌ای و طبقه‌بندی با انتخاب Top-30 درون train fold را اجرا می‌کنند؛ هنوز در MATLAB runtime تأیید نشده‌اند.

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
- `results/paper_connectivity_summary_<siftTag>.csv`، نتایج raw و فایل edge selection

- `results/logs/` و `results/figures/`

## نکات علمی
- هر دو recording هر سوژه باید در یک fold قرار گیرند؛ این اصل در نسخه‌ی subject-wise موجود رعایت شده است.
- انتخاب Top-K در Step5 فقط روی train fold انجام می‌شود.
- Step5 هفت مدل × هفت مجموعه‌ی ویژگی را می‌آزماید؛ بهترین Accuracy انتخاب‌شده از میان چندین پیکربندی، برآورد نهایی unbiased نیست. برای گزارش نهایی از nested CV یا test مستقل استفاده کنید.
- نتایج paper-style و subject-wise را جداگانه گزارش کنید.
