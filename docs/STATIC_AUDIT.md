# Static audit — EEG_MWL

Date: 2026-12-12

## Repository inventory
- مخزن در حال حاضر شامل 73 فایل tracked است (46 فایل MATLAB: 24 فایل ریشه و 22 helper در `utils/`).
- کدهای پایه‌ی v7 حفظ شده‌اند؛ مراحل تشخیصی و SIFT/dDTF به‌صورت افزایشی اضافه شده‌اند.
- Steps12–16 و مستندات SIFT/پروتکل بعداً به آن اضافه شده‌اند.
- `run_all.m` فقط Steps1–9 را اجرا می‌کند؛ Steps10–16 اختیاری/تشخیصی‌اند.

## Hardening
- `step3_preprocess` cacheهای ناقص را با `whos('-file',...)`، ابعاد و metadata رد می‌کند.
- `mwl_features` برای پنجره‌های flat/near-zero مقدار finite تولید می‌کند و Step1 این حالت را تست می‌کند.
- Step13 ساختار validation SIFT را از `PCstats.PC`, `stabilitystats.stability` و whiteness fields می‌خواند؛ parameter ratio و rank مؤثر را ثبت می‌کند؛ تعداد سوژه‌ها، یکتایی filename و تطبیق label/condition را پیش از fit اعتبارسنجی می‌کند؛ پارامترهای قابل مشاهده‌ی ADMM، محدودیت ثبت lambda خودکار و caveat مربوط به جریمه‌ی dense AIC در Group Lasso را در metadata ذخیره می‌کند.
- Steps13–15 هویت cache را با subject، condition، filename و version تطبیق می‌دهند؛ Step14 علاوه بر آن dimensions، منبع MVAR و `absvalsq=true` را کنترل می‌کند.
- Step16 edge ranking را با inner 7-fold univariate LDA/AUC فقط روی outer-train انجام می‌دهد؛ metrics پنجره، recording و subject جدا هستند و metadata زمان پنجره/ترتیب edge کنترل می‌شود.
- `mwl_make_folds` ورودی و تعداد گروه‌ها را اعتبارسنجی می‌کند؛ Step1 برای عدم نشت subject و توازن کلاس‌ها regression test دارد.
- Step13a تعداد نقاط زمانی رگرسیون پس از lag loss و نسبت ضرایب dense VAR به نقاط زمانی train را برای هر Order ذخیره می‌کند؛ در split 80/20 این نسبت برای p=1/2/3 حدود 0.320/0.641/0.962 است. این شاخص، تعداد سطرهای اسکالر ماتریس بلوکی ADMM نیست و sparsity مؤثر را لحاظ نمی‌کند. Step13a مسیر pilot دو-subject ADMM را با split زمانی 80/20 بررسی می‌کند؛ transform فقط از train تخمین زده می‌شود، خطای preprocessing هر پنجره جداگانه ثبت می‌شود، نام خروجی به پیکربندی pilot وابسته است و Summary حتی در نبود fit معتبر نیز ساخته می‌شود. Summary تعداد تلاش‌ها، همگرایی، پایداری، fitهای امتیازدهی‌شده، موارد ناپایدار و شکست‌ها را جدا می‌کند؛ score یک‌گام‌به‌جلو است و solver فقط در صورت برآورده‌شدن residualهای primal/dual و spectral radius کمتر از یک امتیاز می‌گیرد. Step1 نیز leakage helper، positive-control مصنوعی AR(1)، VAR(2) غیرمتقارن برای کنترل جهت ضرایب و ترتیب lagها، پایداری companion matrix و سازگاری summary قدیمی `Cond`/`Condition` را تست می‌کند.

## Automated repository checks
- GitHub Actions workflow در `.github/workflows/static-audit.yml`، `tools/audit_repo.py` را روی push/PR اجرا می‌کند.
- Static repository contract checks در commit `381e684` موفق شدند. این checks قراردادهای summary failure-inclusive، denominatorهای واقعی Solver، خروجی‌های config-specific، regression control غیرمتقارن VAR(2)، محاسبه‌ی عددی نسبت dense VAR parameter/time-sample، گسترش کامل Orderهای 1–3 و مرز inclusive فرکانس 45Hz در PSD Gamma را پوشش می‌دهند. CI فقط قراردادهای ایستا را اجرا می‌کند و MATLAB را اجرا نمی‌کند. این تست‌ها window count، config، field contracts، هویت cacheها، قرارداد Step13a و همخوانی Step15/16 را بررسی می‌کنند؛ MATLAB را اجرا نمی‌کنند.

## مواردی که هنوز runtime-verified نیستند
- MATLAB syntax/runtime.
- EEGLAB، ICLabel، DIPFIT و SIFT 1.6 integration.
- `step1_env_test`, `run_selftest`, `smoke_test_v7`.
- اجرای Steps12–16 و دقت‌های حاصل.
- پایداری 14-channel MVAR با 6s windows در شرایط rank/parameter ratio فعلی.

## Methodological warnings
- برای 14 کانال و 6 ثانیه، p=3 نسبت≈0.766 دارد؛ این از حد سخت 1 عبور نمی‌کند اما حدود 7.7 برابر حد توصیه‌شده‌ی SIFT یعنی 0.1 است. Vieira-Morf باید فقط به‌عنوان حساسیت/مرجع بررسی شود و Group Lasso ADMM نیز مقایسه شود. در ADMM، lambda خالی با heuristic داخلی per-window انتخاب می‌شود؛ مقدار واقعی هر پنجره از MODEL قابل بازیابی نیست.
- CAR می‌تواند rank مؤثر را به 13 کاهش دهد.
- `absvalsq=true`، میانگین‌گیری dDTF در باند و model-fitting options فرض‌های مستند هستند.
- Step16 split trackهای window-random، recording-grouped و subject-grouped را جدا نگه می‌دارد؛ علاوه بر window/recording metrics، میانگین صحت recordingها برای هر subject را نیز جداگانه گزارش می‌کند.
- outer 70/30 و hyperparameter tuning کامل هنوز باقی است.
- Step13a فقط pilot دو-subject و 9 پنجره‌ی منتخبِ غیرهم‌پوشان از recordingهای یکسان است؛ وابستگی زمانی ممکن است باقی بماند و این پنجره‌ها تکرار مستقل recording-level نیستند. نتایج جایگزین runtime validation یا انتخاب نهایی Order نیستند.

## Conclusion
Static completeness and API-source inspection are not substitutes for a MATLAB/SIFT run. هیچ Accuracy جدیدی تا اجرای موفق pipeline گزارش نمی‌شود.