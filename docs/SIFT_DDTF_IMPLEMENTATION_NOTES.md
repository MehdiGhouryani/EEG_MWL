# پیاده‌سازی SIFT / MVAR / dDTF — یادداشت فنی

## آنچه از مقاله‌ی NCIM 2025 گزارش شده
منبع: Hasan et al. (2025), DOI 10.1109/NCIM65934.2025.11159948.

- STEW، 48 شرکت‌کننده، 14 کانال، 128 Hz و 150 ثانیه برای هر condition.
- پنجره‌ی لغزان 6 ثانیه با گام 4 ثانیه؛ انتظار 37 ماتریس dDTF برای هر recording.
- پنج باند: delta 2–4، theta 4–8، alpha 8–13، beta 13–32، gamma 32–45 Hz.
- برای هر اتصال جهت‌دار و باند، AUC با LDA و 7-fold CV گزارش شده و 30 اتصال برتر در هر باند انتخاب می‌شوند.
- هدف‌های گزارش‌شده: Connectivity/Top-150/SVM=86%; Connectivity+PSD/Top-150/NB=89.3%; Connectivity+Statistical/Theta/DT=93%; Statistical+PSD/Gamma/NN=93%.
- مقاله به AIC، residual whiteness، consistency و stability اشاره می‌کند، اما همه‌ی جزئیات order، estimator، taper، normalization و variant dDTF را تعیین نمی‌کند.

## تطبیق API با SIFT
کد مخزن با ساختارهای API موجود در سورس رسمی SIFT تطبیق داده شده است؛ این تطبیق استاتیک است و جای نصب و اجرای نسخه‌ی دقیق مورد استفاده (SIFT 1.6) را نمی‌گیرد.

- Model-order selection: `pop_est_selModelOrder` / `est_selModelOrder`
- Fit: `pop_est_fitMVAR` / `est_fitMVAR`
- Validation: `pop_est_validateMVAR` / `est_validateMVAR`
- Connectivity: `pop_est_mvarConnectivity` / `est_mvarConnectivity`
- SIFT در خروجی validation، `PCstats.PC` و `stabilitystats.stability` را به‌صورت ساختار نگه می‌دارد؛ Step13 اکنون همین فیلدها را می‌خواند، نه اینکه struct را مستقیماً به double تبدیل کند.
- `est_mvarConnectivity`، `Conn.erWinCenterTimes` را بر حسب ثانیه نسبت به شروع epoch می‌دهد؛ Step15 زمان مرکز پنجره‌ها را با 3، 7، …، 147 ثانیه کنترل می‌کند.
- SIFT خروجی connectivity را با ابعاد `channels × channels × frequencies × windows` ذخیره می‌کند.

منابع فنی:
- [SIFT model fitting and validation](https://eeglab.org/plugins/SIFT/Chapter-5.4.-Model-Fitting-and-Validation.html)
- [SIFT connectivity estimation](https://eeglab.org/plugins/SIFT/Chapter-5.5.-Connectivity-Estimation.html)
- [SIFT function reference](https://eeglab.org/plugins/SIFT/Function-Reference.html)

## وضعیت کد در مخزن

### Step13 — `step13_mvar_fit_validate.m`
- هر recording و هر دو preprocessing version A/B را جداگانه پردازش می‌کند.
- SIFT CAT preparation، AIC order selection، MVAR fit و validation با residual whiteness، consistency و stability.
- خروجی cache شامل EEG/MVAR و metadata؛ index شامل subject، condition، version، order، تعداد پنجره و وضعیت است.
- Step13 از SIFT `est_dispMVARParamCheck` استفاده می‌کند و rank مؤثر داده را ثبت می‌کند. برای Vieira-Morf، پیش از order selection نسبت max order بررسی می‌شود؛ اگر از 1 بیشتر باشد، جست‌وجو اصلاً شروع نمی‌شود. با 14 کانال و 768 نمونه، حداکثر order مجاز تحت این شرط 3 است و با `MWL_SIFT_MORDER_MAX` تنظیم می‌شود. ratio برای p=3 هنوز 0.766 است و این صرفاً شرط لازم است، نه تضمین کیفیت. همچنین اگر order منتخب ratio بالاتر از 1 ایجاد کند، fit نهایی متوقف می‌شود؛ اگر حتی یکی از 37 پنجره ناپایدار باشد، recording رد می‌شود و Step14 اجازه‌ی استخراج dDTF از آن را نمی‌دهد.
- ساختار validation در metadata شامل نرخ whiteness، consistency و stability به‌صورت summary و آرایه‌های per-window نگهداری می‌شود.

### Step14 — `step14_dDTF_extract.m`
- استخراج `dDTF` در فرکانس‌های 2:45 Hz.
- ابعاد مورد انتظار: 14×14×44×37.
- `absvalsq=true` به‌صورت صریح تنظیم شده است؛ بنابراین خروجی squared modulus است. مقاله variant دقیق و نحوه‌ی modulus را کامل مشخص نکرده و این تصمیم باید به‌عنوان فرض بازتولید گزارش شود.
- cache با source MVAR، subject، label، version، method، ابعاد و تنظیم absvalsq اعتبارسنجی می‌شود.

### Step15 — `step15_connectivity_features.m`
- برای هر recording، 37 ردیف نمونه‌ی پنجره‌ای می‌سازد.
- `Xstat`: 770 ویژگی Statistical+PSD از `mwl_features` روی همان پنجره‌های 6s/4s.
- `Xconn`: 980 ویژگی Connectivity (5 باند × 14 × 14).
- dDTF در هر باند با میانگین فرکانس‌های داخل آن باند تجمیع می‌شود؛ این فرض صریح اجرایی است.
- قطر ماتریس در cache نگه داشته می‌شود، ولی Step16 هنگام انتخاب اتصال آن را حذف می‌کند.
- جهت edgeها با RowChannel/ColumnChannel و ترتیب MATLAB column-major ذخیره می‌شود. در پیاده‌سازی SIFT، ماتریس انتقال DTF(i,j) جهت j→i را دارد؛ بنابراین column channel منبع و row channel مقصد/گیرنده است. این قرارداد در metadata cache نیز ثبت شده و بهتر است با یک VAR مصنوعی known-direction در MATLAB تأیید شود.

### Step16 — `step16_paper_classify.m`
- چهار target: Gamma Statistical+PSD/NN؛ Theta Connectivity+Statistical/DT؛ Connectivity Top-150/SVM؛ Connectivity+PSD Top-150/NB.
- سه track: random window، recording-grouped و subject-grouped 7-fold.
- انتخاب Top-30 هر باند با inner 7-fold univariate LDA score و AUC انجام می‌شود؛ تمام inner folds فقط از outer-training rows ساخته می‌شوند.
- edge ranking برای هر band/outer fold یک‌بار محاسبه و بین targetهای مرتبط reuse می‌شود.
- خروجی window metrics، recording metrics پس از majority vote و subject accuracy را گزارش می‌کند. Subject accuracy میانگین درستی predictionهای recording هر subject است؛ SD بین subjectها و تغییر mean در repeatها نیز ذخیره می‌شوند.
- مدل‌های طبقه‌بندی از تنظیمات ثابت `mwl_train_predict` استفاده می‌کنند؛ hyperparameter tuning کامل و outer 70/30 holdout هنوز اضافه نشده‌اند.

## ریسک بحرانی: کفایت داده برای MVAR

SIFT در `est_checkMVARParams` نسبت تعداد پارامترهای AR به داده را این‌گونه محاسبه می‌کند:

`ratio = M^2 × p / (windowSamples × trials)`

برای 14 کانال، 128 Hz و پنجره‌ی 6 ثانیه:
- تعداد نمونه در پنجره: 768
- p=1: ratio ≈ 0.255
- p=3: ratio ≈ 0.766
- p=20: ratio ≈ 5.104

طبق `est_checkMVARParams` در سورس رسمی SIFT، برای estimator بدون regularization نسبت باید حداکثر 1 باشد و کمتر از 0.1 برای نتایج بهتر توصیه می‌شود. در نتیجه p=3 با ratio≈0.766 فقط از حد سخت عبور نمی‌کند و حدود 7.7 برابر حد توصیه‌شده است؛ این را نباید order امن یا مدل باکیفیت تلقی کرد. بازه‌ی 1–20 با Vieira-Morf نامعتبر است و Step13 پیش از order selection آن را متوقف می‌کند. Vieira-Morf طبق مستندات SIFT زمانی مناسب است که نمونه‌ها به‌طور محسوسی از پارامترها بیشتر باشند. در مقابل، مستندات `mvar_glADMM` صراحتاً آن را برای سیستم‌های underdetermined و داده‌ی کم/کانال زیاد معرفی می‌کنند. بنابراین باید Vieira-Morf (فقط به‌عنوان مرجع حساسیت با ratio هشداردهنده) و Group Lasso ADMM روی smoke subset مقایسه شوند؛ انتخاب نهایی صرفاً با Accuracy انجام نشود. نکته‌ی بازتولیدپذیری: در SIFT، اگر `admm_args.lambda` خالی باشد، `admm_gl` برای هر پنجره به‌صورت داخلی `0.1*lambda_max` را انتخاب می‌کند، اما `MODEL.lambda` مقدار خالی اولیه را نگه می‌دارد و مقدار عددی واقعی هر پنجره را برنمی‌گرداند. Step13 اکنون mode و پارامترهای قابل مشاهده‌ی `lambda/rho/alpha` را ذخیره می‌کند و صریحاً اعلام می‌کند که مقادیر realized lambda در این مسیر API در دسترس نیستند؛ برای گزارش دقیق باید lambda صریح تعیین شود یا estimator برای ثبت مقدار داخلی instrument شود. محدودیت دوم: `est_selModelOrder` در SIFT برای AIC تعداد پارامترها را `M^2*p` می‌گیرد و جریمه را برای Sparsity یا effective degrees of freedom در Group Lasso اصلاح نمی‌کند. بنابراین order منتخب ADMM با AIC فعلی فقط exploratory است؛ انتخاب نهایی باید با پیش‌بینی خارج از نمونه/اعتبارسنجی زمانی مقایسه شود.

## ریسک بحرانی دوم: rank ناشی از CAR
پیش‌پردازش v7 از common average reference استفاده می‌کند؛ در حالت ایده‌آل این transform rank را یک واحد کم می‌کند. در نتیجه 14 کانال ممکن است فقط 13 درجه‌ی آزادی مستقل داشته باشند. Step13 rank مؤثر را ثبت می‌کند، اما فعلاً مدل 14-channel را بدون projection تغییر‌یافته نگه می‌دارد تا انطباق 14 کانال با مقاله از دست نرود. پایداری و شناسایی‌پذیری مدل باید در اجرای واقعی بررسی شود.

## فرض‌هایی که مقاله کامل مشخص نکرده است
1. Vieira-Morf algorithm.
2. Hamming taper.
3. detrend خطی و normalization زمانی/ensemble در SIFT modeling.
4. جست‌وجوی model order در بازه‌ی 1–20 و تبدیل میانگین AIC-optimal orderهای پنجره‌ای به یک order ثابت برای fit نهایی.
5. `absvalsq=true` در dDTF.
6. میانگین‌گیری فرکانسی داخل هر باند در Step15.
7. واحد نمونه‌گیری classifier برای 37 پنجره و ترتیب دقیق 70/30 با 7-fold.

این موارد فرض اجرایی‌اند و نباید به مقاله نسبت داده شوند.

## مواردی که هنوز باید انجام شوند
1. اجرای Steps13–16 روی MATLAB و SIFT 1.6 نصب‌شده و رفع هر خطای واقعی API/runtime.
2. بررسی خروجی preflight، rank مؤثر، whiteness، consistency و stability برای تمام recordingها.
3. مقایسه‌ی Vieira-Morf با یک estimator regularized در چارچوب پارامترهای قابل دفاع.
4. تطبیق معنای جهت edge با SIFT.
5. پیاده‌سازی outer 70/30 paper-style و nested tuning؛ حفظ subject-grouped benchmark مستقل.
6. ثبت Accuracy فقط پس از اجرای موفق و ذخیره‌ی فایل‌های خروجی واقعی.

## اصل جلوگیری از نشت
Top-30 selection و هرگونه scaling/tuning باید فقط روی outer training set انجام شود. در Step16، inner 7-fold LDA-AUC روی outer-train اجرا می‌شود؛ outer-test تنها برای پیش‌بینی نهایی استفاده می‌شود. Track window-random عمداً به‌عنوان diagnostic جدا باقی می‌ماند و نباید به‌عنوان subject-independent گزارش شود.
## Pilot out-of-sample validation for ADMM (Step13a)

A separate diagnostic, `step13a_mvar_oos_order_validation`, was added before the final SIFT MVAR stage. It is intentionally restricted to exactly two subjects and evaluates both conditions and preprocessing versions A/B. It samples nine approximately evenly spaced, non-overlapping windows from the 37-window 6 s / 4 s schedule and compares candidate orders 1, 2 and 3.

For each selected window, the first 80% of samples are the chronological training segment and the final 20% are held out. Temporal normalization statistics and one global linear trend are estimated only from training samples, then applied unchanged to the test samples. No taper is used in this prediction diagnostic; this is deliberate because the goal is one-step-ahead forecasting rather than reproducing the final full-window, tapered SIFT fit. The validation transform is intentionally leakage-safe but is not identical to the final SIFT window preprocessing. The ADMM lambda is computed from the training design matrix using SIFT's own `0.1*lambda_max` rule. Step13a calls SIFT's `admm_gl` solver with the same block-diagonal design matrix/group layout and coefficient reconstruction used by `mvar_glADMM`, so it can retain the solver's primal/dual residual history. A fit is scored only if both residuals satisfy their tolerances and the VAR companion-matrix spectral radius is below one. Unstable fits are retained in the raw CSV with a separate status and excluded from NRMSE summaries. Lambda, iteration count and final residual/tolerance values are recorded.

The raw CSV also records the preprocessing cache modification timestamp and SIFT configuration tag for traceability.

Per-window preprocessing failures are recorded for each candidate order instead of aborting the entire pilot. Output names include the effective pilot configuration to avoid overwriting results from a different setup.

The raw pilot output records the regression time points after lag loss (`nTrain-p`) and the dense VAR parameter-to-time-sample ratio. For 14 channels and 614 training samples, p=1/2/3 gives approximately 0.320/0.641/0.962. This is a ratio per temporal regression point, not the scalar row count of the full block-diagonal ADMM matrix, and it does not represent Group Lasso effective degrees of freedom.

Convergence rate uses only actual ADMM solver invocations as its denominator; stability rate is conditional on converged fits; score rate is relative to all planned fit attempts.

The summary is now written even when no fit is scoreable. It reports attempts, ADMM convergence, stability, scored fits, unstable fits and failures separately; predictive metrics are computed only from converged, stable fits.

Summary rows are grouped by subject, condition, preprocessing version and model order, so the two pilot subjects are not pooled into a single mean.

The score is mean per-channel NRMSE on the held-out samples, normalized by training-segment channel standard deviation. A zero-prediction baseline is reported alongside it. Positive relative improvement means the fitted VAR predicts better than that baseline. Predictions are one-step-ahead and use observed previous test samples as lag inputs.

This pilot is not part of the paper's reported protocol, does not change Step13's AIC order selection, and is not evidence that the final full-window SIFT model is validated. The nine selected windows do not directly overlap, but they come from the same recordings and may remain serially dependent; they are not independent recording-level replicates. The two-subject run is an implementation/diagnostic check only. If p=3 is the best candidate, it is a boundary result and the candidate range must be expanded before selecting an order.


## Preprocessing summary schema

The preprocessing summary now writes the canonical `Condition` column. The shared helper `mwl_normalize_preproc_summary` accepts older summaries that used `Cond`, rejects conflicting duplicate columns, and is called by both Step13 and Step13a. Step1 includes a regression test for this compatibility path.
