# راهنمای اجرای EEG_MWL

[شروع سریع، دریافت داده و خروجی‌ها](../README.md)

## اجرای نهایی

```matlab
run_all
run_optimize(2);
```

اگر مرحلهٔ ۳ و ۴ قبلاً اجرا شده‌اند، فقط دستور دوم را اجرا کنید. نتیجهٔ مرجع در [results/final](../results/final/README.md) ثبت شده است. خروجی جدید در `results/optimization_v2_asr0_eye050/` ذخیره می‌شود.

## اجرای محلی و رفع خطا

- در MATLAB از پوشهٔ حاوی `run_all.m` شروع کنید. با `ver` نصب سه جعبه‌ابزار و با `system('git --version')` دسترسی به Git را بررسی کنید.
- `run_all` برای دادهٔ واقعی است. اگر قبلاً حالت مصنوعی را فعال کرده‌اید، `setenv('MWL_DATASET','STEW')` را اجرا کنید.
- اگر ZIP در Downloads است، دستور زیر فایل‌ها را در محل درست می‌گذارد و فایل‌های هم‌نام را جایگزین می‌کند. نام و مسیر را مطابق فایل خود تغییر دهید.

```matlab
prepare_data('C:\Users\Me\Downloads\STEW Dataset.zip')
run_all
```

- برای بررسی مستقل فایل‌های استخراج‌شده، `step2_load_STEW` را اجرا کنید. در `results/metadata_STEW.csv` باید ۹۶ ردیف با وضعیت ok ببینید. هر فایل ۱۹۲۰۰ نمونه × ۱۴ کانال با مقادیر متناهی دارد. فایل‌های ناقص را با `prepare_data` از یک ZIP کامل بازیابی کنید.
- اگر EEGLAB از قبل روی Path یا در `eeglab/` باشد، برنامه آن را تغییر نمی‌دهد. در صورت مشکل، `which eeglab -all` را بررسی کنید. برای نصب آفلاین [راهنمای وابستگی‌ها](../eeglab/README.md) را ببینید.
- بعد از قطع اجرا، دوباره `run_all` را فراخوانی کنید. مرحلهٔ ۳ مشخصات فایل و تنظیمات را با کش تطبیق می‌دهد. در صورت تغییر نسخهٔ EEGLAB یا تغییر محتوا با اندازه و زمان یکسان، پوشهٔ `results/preproc_asr0_eye050` را پیش از اجرا به بیرون پروژه منتقل کنید. مرحلهٔ ۹ ICA را دوباره محاسبه می‌کند.
- برای عیب‌یابی پس از نصب EEGLAB، `step1_env_test`، `smoke_test_v7` و `run_selftest` در دسترس‌اند. اجرای عادی به فراخوانی جداگانهٔ این تست‌ها نیاز ندارد.

## GitHub Actions

در تغییرات MATLAB، اجرای پیش‌فرض شامل آزمون‌های پایه، نصب نسخهٔ ثابت EEGLAB با افزونه‌ها، smoke test و پردازش مصنوعی است. در اجرای دستی با integration=false فقط آزمون‌های پایه اجرا می‌شوند. [آخرین اجرای کامل موفق](https://github.com/MehdiGhouryani/EEG_MWL/actions/runs/50352373518) مراحل پایه، کنترل‌ها و هر دو مرحلهٔ بهینه‌سازی را با دادهٔ مصنوعی پوشش داد. خروجی‌های آزمایشی از داده و نتایج واقعی جدا هستند.

## تحلیل‌های تشخیصی و پروتکل (اختیاری)

مراحل این بخش برای اجرای نهایی لازم نیستند.
```matlab
step10_ic_profiles
step11_blinkfree
step12_protocol_sensitivity
```

پیش از Step13، یک آزمایش pilot مستقل برای ارزیابی پیش‌بینی خارج از نمونه‌ی Group Lasso ADMM اضافه شده است. این مرحله فقط دو subject می‌پذیرد، هر دو condition و نسخه‌های A/B را بررسی می‌کند، 9 پنجره‌ی تقریباً یکنواخت از 37 پنجره را انتخاب می‌کند و Orderهای 1 تا 3 را با split زمانی 80/20 می‌سنجد. نرمال‌سازی و یک روند خطی global فقط روی بخش train برازش می‌شوند و بدون تغییر روی test اعمال می‌شوند؛ taper عمداً در این آزمون پیش‌بینی به‌کار نمی‌رود. این transform برای holdout پیش‌بینی تعریف شده و عین preprocessing پنجره‌ی کامل SIFT نیست. مقدار lambda برای هر fit با heuristic `0.1*lambda_max` خود SIFT محاسبه و به‌صورت صریح به solver داده می‌شود تا قابل ثبت باشد. Step13a solver را با همان ساختار design matrix و groupها اجرا می‌کند و فقط در صورت عبور residualهای primal و dual از tolerance و پایداربودن ماتریس companion، پیش‌بینی را امتیازدهی می‌کند. مدل ناپایدار در CSV با status جداگانه ثبت می‌شود و وارد میانگین NRMSE نمی‌شود. این یک diagnostic مستقل است، AIC فعلی Step13 را تغییر نمی‌دهد و به‌تنهایی مدل نهایی یا بازتولید مقاله را تأیید نمی‌کند. ۹ پنجره‌ی انتخاب‌شده با فاصله‌ی زمانی کافی هستند و خودشان هم‌پوشانی ندارند؛ بااین‌حال هر ۹ پنجره از همان recording می‌آیند و به‌دلیل وابستگی زمانی، ۹ تکرار مستقل یا ۹ نمونه‌ی مستقل آماری محسوب نمی‌شوند.

```matlab
setenv('MWL_SIFT_SUBJECTS','1,2')
setenv('MWL_SIFT_ALGORITHM','Group Lasso (ADMM)')
setenv('MWL_SIFT_MORDER_MAX','3')
step13a_mvar_oos_order_validation
```

مرز نهایی باند Gamma در PSD نیز به‌صورت inclusive روی 45Hz اعمال می‌شود تا با باند Gamma در Step15/dDTF سازگار باشد؛ مرزهای میانی همچنان نیمه‌بازند تا bin مرزی دوبار شمرده نشود.

Step3 در نسخه‌ی جدید ستون `Condition` را در summary می‌نویسد؛ برای سازگاری، Step13 و Step13a نام قدیمی `Cond` را نیز هنگام خواندن به `Condition` تبدیل می‌کنند.

در فایل raw، زمان تغییر cache پیش‌پردازش (`PreprocCacheDatenum`) و شناسه‌ی تنظیمات SIFT (`SiftConfigTag`) نیز ثبت می‌شوند تا منبع داده و پیکربندی هر fit قابل ردیابی باشد.

خطای preprocessing در هر پنجره به‌صورت failure همان پنجره/Order ثبت می‌شود و کل pilot را بی‌دلیل متوقف نمی‌کند. نام فایل خروجی نیز شامل مشخصات مؤثر پیکربندی pilot است تا اجرای تنظیمات متفاوت روی خروجی قبلی overwrite نشود.

Step13a تعداد نقاط زمانی رگرسیون پس از درنظرگرفتن lagها (`nTrain-p`) و نسبت تعداد ضرایب dense VAR به این نقاط زمانی را برای هر fit ذخیره می‌کند. با 14 کانال و 614 نمونه‌ی train، این نسبت برای p=1/2/3 به‌ترتیب حدود 0.320/0.641/0.962 است. این شاخص نسبت به نقاط زمانی است، نه تعداد کل سطرهای اسکالر ماتریس بلوکی ADMM؛ همچنین sparsity مؤثر Group Lasso را لحاظ نمی‌کند.

`ConvergenceRate` فقط بر اساس دفعات واقعی اجرای ADMM محاسبه می‌شود؛ `StabilityRate` فقط بین fitهای همگرا محاسبه می‌شود و `ScoreRate` سهم fitهای امتیازدهی‌شده از کل تلاش‌هاست.

Summary حتی اگر هیچ fit معتبری تولید نشود ذخیره می‌شود و تعداد تلاش‌ها، همگرایی ADMM، پایداری، fitهای امتیازدهی‌شده، موارد ناپایدار و شکست‌خورده را به تفکیک گروه گزارش می‌کند. معیارهای NRMSE فقط از fitهای پایدار و همگرا محاسبه می‌شوند.

Summary این مرحله بر اساس Subject نیز گروه‌بندی می‌شود تا میانگین دو subject تفاوت عملکرد افراد را پنهان نکند.

خروجی raw و summary با نام `mvar_oos_admm_*.csv` در `results/` ذخیره می‌شوند. در summary مقدار کمتر `MeanTestNRMSE` بهتر است؛ `MeanRelativeImprovement` مثبت یعنی بهتر از پیش‌بینی baseline صفر. اگر Order=3 بهترین نتیجه باشد، چون بالاترین Order آزموده‌شده است، دامنه باید در آزمایش بعدی گسترش یابد و نباید فوراً به‌عنوان Order بهینه انتخاب شود. این pilot را با تعداد دو subject فقط برای کنترل پیاده‌سازی/رفتار اولیه تفسیر کنید.

سپس مراحل اصلی را اجرا کنید:
```matlab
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
