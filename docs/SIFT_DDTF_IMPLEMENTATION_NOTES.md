# طرح پیاده‌سازی dDTF با SIFT 1.6

## روش مقاله‌ی NCIM 2025
منبع: Hasan et al. (2025), DOI 10.1109/NCIM65934.2025.11159948؛ متن کامل عمومی ResearchGate.

- 48 شرکت‌کننده و STEW با 14 کانال، 128 Hz، 150 ثانیه برای هر condition.
- مقاله برای هر recording از پنجره‌ی 6 ثانیه و گام 4 ثانیه استفاده می‌کند و 37 ماتریس dDTF با ابعاد 14×14 گزارش می‌کند.
- باندها: delta 2–4، theta 4–8، alpha 8–13، beta 13–32، gamma 32–45 Hz.
- برای هر اتصال جهت‌دار در هر باند، AUC بر اساس مقادیر dDTF محاسبه می‌شود؛ LDA با 7-fold CV برای امتیازدهی اتصال‌ها استفاده شده است.
- 30 اتصال برتر در هر باند انتخاب می‌شود؛ در نتیجه 150 اتصال در Top-150.
- نتایج جدول مقاله: Connectivity-only / Top-150 / SVM = 86%; Connectivity+PSD / Top-150 / Naive Bayes = 89.3%; Connectivity+Statistical / Theta / DT = 93%; Statistical+PSD / Gamma / NN = 93%.
- مقاله اعتبار مدل MVAR را با stationarity، residual whiteness، consistency، stability و AIC توصیف می‌کند.

## SIFT: توابع رسمی و توالی کار
مستندات رسمی EEGLAB/SIFT: [Model fitting and validation](https://eeglab.org/plugins/SIFT/Chapter-5.4.-Model-Fitting-and-Validation.html)، [Connectivity estimation](https://eeglab.org/plugins/SIFT/Chapter-5.5.-Connectivity-Estimation.html)، [Function reference](https://eeglab.org/plugins/SIFT/Function-Reference.html).

- Model order / fitting: `pop_est_selModelOrder`, `pop_est_fitMVAR`.
- Validation: `pop_est_validateMVAR`.
- Connectivity: `pop_est_mvarConnectivity`.
- توابع سطح پایین: `est_selModelOrder`, `est_fitMVAR`, `est_checkMVARWhiteness`, `est_checkMVARConsistency`, `est_checkMVARStability`, `est_MVARConnectivity`.

SIFT می‌تواند از الگوریتم‌های Vieira-Morf یا ARFIT استفاده کند؛ ARFIT به نصب جداگانه نیاز دارد. مستندات رسمی نمونه‌ی Connectivity را با `dDTF08` (full causal normalization) نشان می‌دهد؛ این نام را تا زمان تأیید دقیق تنظیمات مقاله نباید با dDTF مقاله یکی فرض کرد. مقادیر نمونه‌ی 0.4s/0.01s/ModelOrder=15 در مستندات SIFT فقط تنظیمات مثال‌اند و **نباید به‌عنوان پارامترهای مقاله‌ی NCIM جا زده شوند**.

## ابهام‌های مقاله که باید پیش از پیاده‌سازی ثبت شوند
1. مقاله می‌گوید 70% train / 30% test و نیز 7-fold CV، اما ترتیب/دامنه‌ی اعمال آن‌ها را روشن نمی‌کند.
2. مشخص نیست 37 ماتریس dDTF هر recording چگونه به یک بردار ویژگی برای classifier تبدیل می‌شوند (میانگین، تجمیع پنجره‌ها یا روش دیگر).
3. معلوم نیست قطر ماتریس (self-connections) هنگام رتبه‌بندی حذف می‌شود یا نه.
4. مقاله می‌گوید 30 اتصال در هر باند انتخاب می‌شوند، اما دقیقاً روشن نیست انتخاب Top-30 درون هر train fold و بدون test leakage انجام شده است.
5. جزئیات کامل MVAR order، algorithm، windowing داخلی SIFT و تنظیمات validation در متن مقاله کافی نیست.

هر تصمیم در این موارد باید در Track P به‌عنوان فرض بازتولید ثبت شود، نه اینکه به مقاله نسبت داده شود.

## وضعیت پیاده‌سازی در مخزن
- **انجام‌شده:** `step13_connectivity_windows.m` پنجره‌های بیرونی 6s/4s را از cacheهای A و B می‌سازد؛ برای هر recording باید 37 پنجره‌ی 14×768 ایجاد شود.
- **انجام‌شده:** `utils/mwl_segment_windows.m` segmentation عمومی را انجام می‌دهد؛ `test_window_segmentation.m` تست مستقل ابعاد و مرز اولین/آخرین پنجره را دارد.
- **هنوز اجرا نشده:** تست MATLAB و تولید cache واقعی؛ MATLAB/Octave در محیط فعلی موجود نیست.
- **بعدی:** SIFT MVAR fit/validation و استخراج dDTF.

## مراحل بعدی
1. `step14_mvar_fit_validate.m`: برازش MVAR و اعتبارسنجی هر recording/condition با SIFT؛ ذخیره‌ی مدل‌ها و diagnostics.
2. `step15_dDTF_extract.m`: استخراج dDTF در پنج باند از هر یک از 37 پنجره.
3. `step16_connectivity_features.m`: تبدیل 37 ماتریس به feature tensor/recording-level feature با فرض مستند.
4. `step17_connectivity_select.m`: امتیازدهی AUC اتصال‌ها با LDA و انتخاب Top-30 در هر باند فقط در train fold.
5. `step18_paper_classify.m`: بازسازی جدول‌های مقاله و مدل‌های هدف.
6. تست‌های unit برای ابعاد، ترتیب source→target، فرکانس‌ها، self-links، پایداری مدل و نبود leakage.

## نکته‌ی روش‌شناختی
پنجره‌های 6s/4s در مقاله، segmentation بیرونی برای ساخت 37 dDTF matrix هستند. آن‌ها را با پارامترهای sliding-window داخلی MVAR در SIFT یکی نگیریم. SIFT به‌طور جداگانه برای fit/validate مدل VAR پارامترهای مدل و پنجره‌ی مناسب می‌خواهد؛ این بخش باید با تعداد کانال‌ها، طول داده و validation واقعی انتخاب شود.
