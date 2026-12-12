# طرح پیاده‌سازی dDTF با SIFT 1.6

## روش گزارش‌شده در مقاله‌ی NCIM 2025
منبع: Hasan et al. (2025), DOI 10.1109/NCIM65934.2025.11159948؛ متن کامل عمومی ResearchGate.

- 48 شرکت‌کننده و STEW با 14 کانال، 128 Hz، 150 ثانیه برای هر condition.
- مقاله صریحاً می‌گوید پنجره‌ی 6 ثانیه با گام 4 ثانیه روی EEG لغزانده شده و برای هر recording تعداد 37 ماتریس dDTF با ابعاد 14×14 به دست آمده است.
- با توجه به اینکه مقاله از SIFT 1.6 استفاده می‌کند و SIFT همین پارامترها را به‌عنوان sliding-window MVAR fit تعریف می‌کند، تفسیر اجرایی مناسب این است که 6s/4s به پارامترهای پنجره‌ی MVAR در SIFT داده شوند؛ **نباید ابتدا 37 قطعه را دستی ساخت و سپس دوباره یک sliding window داخلی روی هر قطعه اعمال کرد**.
- باندها: delta 2–4، theta 4–8، alpha 8–13، beta 13–32، gamma 32–45 Hz.
- برای هر اتصال جهت‌دار در هر باند، AUC بر اساس مقادیر dDTF محاسبه می‌شود؛ LDA با 7-fold CV برای امتیازدهی اتصال‌ها استفاده شده است.
- 30 اتصال برتر در هر باند انتخاب می‌شود؛ در نتیجه 150 اتصال در Top-150.
- نتایج جدول مقاله: Connectivity-only / Top-150 / SVM = 86%; Connectivity+PSD / Top-150 / Naive Bayes = 89.3%; Connectivity+Statistical / Theta / DT = 93%; Statistical+PSD / Gamma / NN = 93%.
- مقاله می‌گوید طول پنجره با Variance-Ratio Test و مدل MVAR با residual whiteness، consistency، stability و AIC بررسی/انتخاب شده است؛ جزئیات اجرایی آزمون و محدوده‌ی order به‌طور کامل گزارش نشده‌اند.

## SIFT: توابع رسمی و توالی کار
مستندات رسمی EEGLAB/SIFT:
- [Model fitting and validation](https://eeglab.org/plugins/SIFT/Chapter-5.4.-Model-Fitting-and-Validation.html)
- [Connectivity estimation](https://eeglab.org/plugins/SIFT/Chapter-5.5.-Connectivity-Estimation.html)
- [Function reference](https://eeglab.org/plugins/SIFT/Function-Reference.html)

توابع/فرمان‌های اصلی:
- MVAR fit: `pop_est_fitMVAR` / `est_fitMVAR`
- Validation: `pop_est_validateMVAR`
- Connectivity: `pop_est_mvarConnectivity`
- توابع پایین‌سطح مرتبط: `est_checkMVARParams`, `est_checkMVARWhiteness`, `est_checkMVARConsistency`, `est_checkMVARStability`, `est_MVARConnectivity`.

SIFT از Vieira-Morf و ARFIT پشتیبانی می‌کند؛ ARFIT باید جداگانه نصب شود. مستندات رسمی نمونه‌ی MVAR fitting را با `WindowLength` و `WindowStepSize` تعریف می‌کند و نمونه‌ی connectivity از `dDTF08` (full causal normalization) استفاده می‌کند. چون مقاله فقط dDTF می‌نویسد و variant را مشخص نمی‌کند، dDTF08 باید به‌عنوان فرض بازتولید ثبت شود، نه واقعیت قطعی مقاله.

نمونه‌ی رسمی SIFT با 0.4s/0.01s/ModelOrder=15 صرفاً مثال آموزشی است و **پارامتر مقاله‌ی NCIM نیست**. برای مقاله باید 6s/4s را به‌عنوان sliding-window تنظیم کرد و model order را با AIC و diagnostics داده‌ی واقعی تعیین کرد.

در پیاده‌سازی فعلی، موارد زیر فرض‌های اجرایی‌اند و مقاله آن‌ها را کامل مشخص نکرده است: Vieira-Morf، Hamming taper، detrend خطی، normalization زمانی و ensemble در مرحله‌ی model fitting، جست‌وجوی order از 1 تا 20، و تبدیل میانگین orderهای بهینه‌ی 37 پنجره به یک order ثابت برای fit نهایی. این موارد باید پس از اجرای SIFT و بررسی diagnostics حساسیت‌سنجی شوند.

## ابهام‌های مقاله که باید پیش از پیاده‌سازی ثبت شوند
1. مقاله می‌گوید 70% train / 30% test و نیز 7-fold CV، اما ترتیب/دامنه‌ی اعمال آن‌ها را روشن نمی‌کند.
2. معلوم نیست 37 ماتریس dDTF هر recording چگونه به بردار ویژگی برای classifier تبدیل می‌شوند؛ احتمالاً هر پنجره یک نمونه است، اما متن دقیقاً واحد نمونه‌گیری classifier را روشن نمی‌کند.
3. معلوم نیست قطر ماتریس (self-connections) هنگام رتبه‌بندی حذف می‌شود یا نه.
4. مقاله می‌گوید 30 اتصال در هر باند انتخاب می‌شوند، اما دقیقاً روشن نیست انتخاب Top-30 درون هر train fold و بدون test leakage انجام شده است.
5. جزئیات کامل MVAR order، algorithm، Variance-Ratio Test و variant دقیق dDTF در متن مقاله کافی نیست.

هر تصمیم در این موارد باید در Track P به‌عنوان فرض بازتولید ثبت شود، نه اینکه به مقاله نسبت داده شود.

## وضعیت پیاده‌سازی در مخزن
- **کدنویسی شده:** `step13_mvar_fit_validate.m` برای هر recording و هر دو نسخه A/B، SIFT CAT prep، انتخاب order با AIC، fit مدل با 6s/4s، و validation با whiteness/consistency/stability.
- **کدنویسی شده:** `step14_dDTF_extract.m` برای استخراج dDTF در 2–45 Hz و کنترل ابعاد 14×14×44×37.
- **کدنویسی شده:** `step15_connectivity_features.m` برای ساخت 37 نمونه در هر recording؛ شامل 770 ویژگی Statistical+PSD از `mwl_features` روی همان پنجره‌ها و 980 ویژگی Connectivity (5 باند × 196 row/column edge).
- **کدنویسی شده:** `step16_paper_classify.m` برای چهار target مقاله/مقایسه در سه track (window-level، recording-level، subject-level)، با Top-30 انتخاب‌شده فقط روی train fold.
- **فرض صریح Step15:** dDTF در هر باند با میانگین فرکانس‌های داخل باند تجمیع می‌شود؛ قطر ماتریس نگه داشته می‌شود؛ ترتیب edgeها column-major و با نام RowChannel/ColumnChannel ثبت می‌شود.
- **محدودیت Step16:** انتخاب فعلی از empirical univariate rank-AUC روی train fold استفاده می‌کند؛ این leakage-safe است، اما دقیقاً معادل AUC مبتنی بر 7-fold LDA در متن مقاله نیست. این قسمت باید در فاز بعدی با پروتکل LDA مقاله همسان شود.
- **هنوز اجرا نشده:** مراحل 13 تا 16 به SIFT 1.6 و MATLAB نیاز دارند و در محیط فعلی اجرا نشده‌اند؛ بنابراین API integration، model diagnostics و Accuracy جدید هنوز runtime-validated نیستند.

## مراحل بعدی
1. اجرای Steps13–16 در MATLAB با SIFT 1.6 و اصلاح خطاهای واقعی.
2. جایگزینی/مقایسه‌ی rank-AUC فعلی با 7-fold LDA-based AUC مطابق متن مقاله، درون train fold.
3. پیاده‌سازی outer 70/30 paper-style برای پنجره‌ها و subject-safe split به‌عنوان track مستقل.
4. nested model/feature selection و گزارش uncertainty در سطح subject.

## نکته‌ی مهم درباره‌ی داده‌ی کافی
SIFT برای VAR با M کانال و order برابر p حداقل M²p داده‌نقطه لازم می‌داند و در عمل حدود 10 برابر آن را برای fit کم‌سوگیری پیشنهاد می‌کند. بنابراین 6s با 14 کانال ممکن است برای orderهای بالا کافی نباشد؛ SIFT باید sanity check نسبت پارامتر به داده و تعداد فرکانس‌های قابل‌برآورد را اجرا کند. اگر مدل با 6s/4s از diagnostics عبور نکند، نباید با نادیده گرفتن هشدارها دقت ظاهری تولید کنیم؛ باید علت را بررسی و انحراف از تنظیم مقاله را مستند کنیم.

## اصل جلوگیری از نشت
AUC/LDA و Top-30 باید فقط روی train data هر fold fit شوند. Test label یا dDTF test نباید در انتخاب اتصال‌ها دخالت کند. اگر مقاله selection را global انجام داده باشد، آن روش فقط در یک replication track جدا و با هشدار leakage گزارش شود.
