# بازسازی پروتکل ارزیابی مقاله NCIM 2025

## آنچه متن مقاله صریحاً می‌گوید
1. 48 مرد، STEW، 14 کانال، 128 Hz.
2. هر condition شامل 150 ثانیه داده است.
3. دقت‌سنجی با 70% train و 30% test و نیز 7-fold cross-validation توصیف شده است.
4. برای dDTF از پنجره‌ی 6s با گام 4s استفاده شده و برای هر recording تعداد 37 ماتریس به دست می‌آید.
5. برای هر اتصال/باند، AUC با LDA و 7-fold CV محاسبه و Top-30 انتخاب می‌شود.
6. معیارهای Accuracy/Precision/Recall/F1 گزارش شده‌اند.

## مواردی که مقاله مشخص نمی‌کند
- آیا 70/30 قبل از 7-fold است یا بعد از آن؟
- آیا 7-fold فقط روی train اجرا شده یا روی تمام داده؟
- آیا split در سطح recording، window یا subject است؟
- آیا 37 پنجره برای classifier نمونه‌های جدا هستند یا ابتدا به recording-level feature تبدیل می‌شوند؟
- آیا Top-30 selection درون train fold انجام شده است؟
- معماری و hyperparameterهای دقیق NN و تنظیمات DT کامل مشخص نیستند.
- جزئیات estimator/order/taper و variant دقیق dDTF کامل نیستند.

## وضعیت پیاده‌سازی در مخزن

### Step16 — چهار target طبقه‌بندی
- `gamma_stat_psd_NN`: Statistical+PSD / Gamma / NN.
- `theta_conn_stat_DT`: Connectivity+Statistical / Theta / DT.
- `conn_top150_SVM`: Top-30 هر یک از پنج باند / SVM.
- `conn_psd_top150_NB`: Top-30 هر باند + PSD / NB.

### انتخاب ویژگی
برای هر outer training fold، AUC هر edge با یک univariate LDA score در inner 7-fold CV محاسبه می‌شود. Inner folds فقط از outer-train ساخته می‌شوند؛ outer-test در رتبه‌بندی edgeها دخالت ندارد. این پیاده‌سازی به توصیف مقاله نزدیک‌تر است، ولی جزئیات دقیق LDA/واحد نمونه‌گیری مقاله همچنان نیازمند تطبیق است.

### سه track ارزیابی
1. **window_7fold:** پنجره‌های تصادفی؛ پنجره‌های هم‌پوشان یک recording ممکن است بین train/test پخش شوند. فقط diagnostic و تفسیر paper-style احتمالی است.
2. **recording_grouped_7fold:** تمام پنجره‌های هر recording در یک fold می‌مانند؛ دو condition یک subject ممکن است در foldهای جدا قرار گیرند.
3. **subject_grouped_7fold:** هر دو recording و تمام پنجره‌های subject در یک fold قرار می‌گیرند؛ مناسب‌تر برای تعمیم به افراد دیده‌نشده.

Step16 window-level metrics، recording-level metrics پس از majority vote روی 37 پنجره، و subject-level accuracy را ذخیره می‌کند. Subject accuracy میانگین صحت دو recording هر فرد است و برای گزارش پراکندگی بین افراد مناسب‌تر از تلقی 37 پنجره به‌عنوان نمونه‌های مستقل است. عنوان subject-grouped به روش split اشاره دارد.

## آنچه هنوز پیاده‌سازی نشده
- outer 70/30 paper-style holdout با 7-fold فقط در training set.
- nested hyperparameter tuning برای NN/DT/SVM/NB.
- CI یا bootstrap در سطح subject.
- تصمیم قطعی درباره‌ی واحد classifier (window vs recording) مطابق مقاله.
- تأیید runtime در MATLAB/SIFT 1.6.

## قواعد جلوگیری از نشت
- Test label نباید در انتخاب Top-30، scaling، imputation، انتخاب باند یا tuning دخالت کند.
- AUC/LDA باید داخل training set هر outer fold محاسبه شود.
- اگر مقاله انتخاب ویژگی global انجام داده باشد، آن روش فقط در replication track جدا و با هشدار leakage گزارش شود.
- window-level، recording-level و subject-grouped نتایج در ستون‌ها/جدول‌های جدا باشند.
- عدد 93% فقط همراه با split، unit of analysis، feature set، model و metric گزارش شود.

## تفسیر نتایج
اگر window-random به 93% نزدیک شود اما recording/subject-grouped پایین‌تر باشد، این اختلاف می‌تواند ناشی از هم‌پوشانی پنجره‌ها و وابستگی داده‌های یک subject باشد. نتیجه‌ی window-random نباید به‌عنوان تعمیم به فرد جدید تعبیر شود.

## تشخیص تکمیلی خارج از پروتکل مقاله
`step13a_mvar_oos_order_validation` یک diagnostic جدید برای Group Lasso ADMM است: پیش‌بینی یک‌گام‌به‌جلو روی بخش زمانی holdout، با preprocessing برازش‌شده فقط روی train. این آزمایش بخشی از روش گزارش‌شده در مقاله نیست و نباید به‌عنوان بازتولید paper protocol معرفی شود. به‌دلیل فقط دو subject و احتمال وابستگی زمانی بین پنجره‌های منتخبِ یک recording، خروجی pilot صرفاً برای بررسی فنی و مقایسه‌ی اولیه‌ی Orderهای 1–3 است؛ پنجره‌های منتخب مستقیماً هم‌پوشانی ندارند و تکرار مستقل recording-level محسوب نمی‌شوند.

## اولویت بعدی
1. اجرای Step13a در MATLAB/SIFT روی دو subject و بازبینی NRMSE و lambdaهای ثبت‌شده.
2. مقایسه‌ی estimatorهای MVAR regularized و unconstrained؛ 14 کانال × 6s در SIFT نسبت پارامتر به داده‌ی بالایی دارد.
3. اجرای outer 70/30 paper-style با inner 7-fold فقط روی train.
4. اجرای subject-grouped benchmark و گزارش recording-level metrics/uncertainty.
5. مقایسه‌ی دو مسیر هدف 93% بدون انتخاب مدل روی test.
