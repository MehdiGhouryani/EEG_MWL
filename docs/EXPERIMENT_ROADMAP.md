# نقشه‌ی راه افزایش Accuracy و بازتولید مقاله

## اصل تصمیم‌گیری
هدف کوتاه‌مدت رسیدن به 93% گزارش‌شده در مقاله‌ی NCIM 2025 است؛ اما هر نتیجه باید با split، feature selection و test set مستقل ثبت شود. دو مسیر موازی خواهیم داشت:

- **Track P — Paper replication:** بازسازی روش و پروتکل مقاله، با فرض‌های اجرایی مستند.
- **Track S — Subject-independent:** تمام ضبط‌ها/پنجره‌های هر سوژه در یک fold؛ انتخاب ویژگی و tuning فقط داخل train fold.

پنجره‌های یک recording یا دو recording یک subject بین train و test پخش نمی‌شوند، مگر در بازتولید جداگانه‌ی پروتکل مقاله که صریحاً با عنوان non-subject-independent علامت‌گذاری شود.

## فازها

### Phase 0 — تثبیت خط پایه
- کد v7 و نتایج A/B ممیزی و مستند شده‌اند.
- بهترین baseline A=76.875% و B=75.000% ثبت شده است.
- اجرای MATLAB در محیط فعلی در دسترس نبود؛ اعداد baseline از CSV و log اجرای قبلی‌اند، نه اجرای مجدد.

### Phase 1 — بازتولید ویژگی‌های مقاله بدون dDTF
1. تطبیق دقیق 10 ویژگی آماری + PSD + DWT/db4.
2. تعریف صریح باندها و نگاشت DWT؛ باندهای تقریبی DWT نباید بی‌دلیل با بازه‌های PSD یکی فرض شوند.
3. تولید feature sets جداگانه: Statistical، PSD، Statistical+PSD، هر باند و all.
4. بازسازی مدل NN و hyperparameterهای قابل استنباط؛ هر مورد نامشخص به‌عنوان فرض ثبت شود.

### Phase 2 — ارزیابی و مدل‌سازی منضبط
1. nested grouped CV برای انتخاب ویژگی و تنظیم hyperparameter.
2. بررسی SVM خطی/RBF، DT، bagged/boosted ensembles، LDA، KNN، NB و NN.
3. mRMR، ReliefF و sequential feature selection فقط درون train fold.
4. ثبت Accuracy، balanced accuracy، precision، recall، F1، ROC-AUC، confusion matrix و CI در سطح subject.
5. تثبیت seedها و گزارش میانگین/انحراف معیار.

### Phase 3 — پیاده‌سازی dDTF مقاله (اولویت اصلی)
1. نصب و version-lock کردن EEGLAB و SIFT 1.6.
2. **کدنویسی شده:** Step13، sliding-window MVAR با WindowLength=6s و WindowStepSize=4s؛ انتخاب order با AIC و validation با whiteness/consistency/stability. از 150s انتظار 37 پنجره است.
3. **کدنویسی شده:** Step14، استخراج dDTF در 2–45 Hz برای ماتریس‌های 14×14×44×37.
4. **کدنویسی شده:** Step15، ساخت ویژگی‌های per-window شامل 770 Statistical+PSD و 980 Connectivity feature؛ تجمیع فرکانسی dDTF با میانگین در هر باند، به‌عنوان فرض شفاف.
5. **باقی‌مانده:** تست واقعی Steps13–15 در MATLAB/SIFT 1.6 و بررسی diagnostics مدل‌ها.
6. **باقی‌مانده:** Step16، انتخاب Top-30 هر باند با AUC/LDA فقط در train data.
7. **باقی‌مانده:** Step17، طبقه‌بندی feature sets مقاله: Connectivity، Connectivity+PSD، Connectivity+Statistical و مسیرهای 93%.
8. تعیین/مستندسازی روش تبدیل 37 پنجره به نمونه‌های classifier؛ مقاله این جزئیات را کاملاً روشن نکرده است.

### Phase 4 — بازسازی پروتکل و مقایسه
1. تفسیر 70/30 + 7-fold را از متن مقاله بازسازی و فرض‌های لازم را آشکارا ثبت کنیم.
2. اجرای paper-style protocol و subject-wise protocol جداگانه.
3. بازتولید دو مسیر 93%: (الف) Statistical+PSD/Gamma/NN؛ (ب) Connectivity+Statistical/Theta/DT.
4. اختلاف نتایج با مقاله، splitها و تعداد نمونه‌ها را توضیح دهیم.

### Phase 5 — بهبودهای فراتر از مقاله
پس از baseline مقاله: time-frequency، relative/log band power، ratios، wavelet packet، entropy و connectivity graph؛ سپس ensemble یا CNN/attention فقط در صورت توجیه تعداد نمونه. هر روش با ablation و nested subject-wise CV ارزیابی شود.

## معیار پذیرش هر بهبود
- کد اجراپذیر و seed ثابت.
- split ثابت و group-safe.
- preprocessing و feature selection فقط با train fold fit شوند.
- هیچ test label یا test statistic وارد tuning نشود.
- بهبود در چند seed/fold پایدار باشد و CI/آزمون آماری گزارش شود.
- عملکرد window-level و recording-level جداگانه گزارش شود.
- کد، config و خروجی خلاصه در commit قابل ردیابی باشند.

## اولویت فعلی
**اولویت 1: بازسازی feature pipeline مقاله و پیاده‌سازی dDTF.** صرفاً تغییر مدل‌ها یا آستانه‌ی ICA بعید است شکاف روش‌شناختی اصلی را ببندد.


## سند پروتکل ارزیابی
ابهام‌های 70/30 + 7-fold و recording-level/window-level/subject-level در [PAPER_PROTOCOL_REPRODUCTION.md](PAPER_PROTOCOL_REPRODUCTION.md) به سه track مستقل تبدیل شده‌اند. هیچ نتیجه‌ای از Track P1/P2 نباید به‌عنوان تعمیم به subject جدید معرفی شود.
