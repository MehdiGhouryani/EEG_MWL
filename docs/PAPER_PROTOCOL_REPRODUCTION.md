# بازسازی پروتکل ارزیابی مقاله NCIM 2025

## آنچه متن مقاله صریحاً می‌گوید
1. 48 مرد، STEW، 14 کانال، 128 Hz.
2. هر condition شامل 150 ثانیه داده است.
3. دقت‌سنجی طبقه‌بندی با 70% train و 30% test و نیز 7-fold cross-validation توصیف شده است.
4. برای dDTF هر recording به 37 پنجره‌ی 6 ثانیه‌ای با گام 4 ثانیه تبدیل می‌شود.
5. برای هر اتصال جهت‌دار و باند، AUC با LDA و 7-fold CV محاسبه و Top-30 انتخاب می‌شود.
6. جدول‌ها Accuracy/Precision/Recall/F1 را گزارش می‌کنند.

## مواردی که مقاله مشخص نمی‌کند
- آیا 70/30 قبل از 7-fold است یا بعد از آن؟
- آیا 7-fold روی train-only اجرا شده یا روی تمام داده؟
- آیا split در سطح recording، window یا subject است؟
- آیا 37 پنجره برای هر recording به‌صورت جداگانه نمونه‌ی classifier هستند یا ابتدا به یک recording-level feature تبدیل می‌شوند؟
- آیا Top-30 selection درون train fold انجام می‌شود یا با کل داده؟
- معماری و hyperparameterهای دقیق NN و تنظیمات DT مشخص نیستند.

## سه پروتکل جداگانه‌ای که باید آزمایش شوند

### P1 — 70/30 recording-level holdout
- Stratified random split روی 96 recording؛ 70% train، 30% test.
- 7-fold CV فقط داخل train برای انتخاب مدل/تنظیمات.
- Feature selection فقط روی train fold؛ در پایان روی کل train دوباره fit و یک‌بار روی test ارزیابی شود.
- این track می‌تواند به متن 70/30 + 7-fold نزدیک باشد، اما subject-independent نیست؛ دو recording یک فرد ممکن است در دو سمت split قرار گیرند.

### P2 — Window-level paper interpretation
- 37 پنجره‌ی هر recording به نمونه‌های جدا تبدیل شوند.
- 70/30 یا 7-fold روی پنجره‌ها اجرا شود، فقط اگر این تفسیر با شکل/جدول‌های مقاله سازگار باشد.
- پنجره‌های یک recording ممکن است در train و test پخش شوند؛ این کار احتمالاً عملکرد را خوش‌بینانه می‌کند و باید صرفاً به‌عنوان paper-style diagnostic گزارش شود، نه تعمیم به سوژه‌ی جدید.
- این track نباید جایگزین ارزیابی recording/subject-level شود.

### S1 — Subject-independent evaluation
- تمام پنجره‌ها و هر دو condition هر subject در یک fold بمانند.
- تمام preprocessingهای داده‌محور، feature selection و tuning فقط روی train subjects fit شوند.
- گزارش میانگین و SD روی folds/repeats، subject-level CI، balanced accuracy و confusion matrix.
- این track معیار تعمیم به افراد دیده‌نشده است.

## قواعد مشترک برای جلوگیری از نشت
- برچسب test نباید در انتخاب Top-30 اتصال، feature scaling، imputation، انتخاب باند، انتخاب مدل یا تنظیم hyperparameter دخالت کند.
- AUC/LDA برای رتبه‌بندی اتصال‌ها باید داخل training data هر fold محاسبه شود.
- اگر مقاله از انتخاب ویژگی global استفاده کرده باشد، نسخه‌ی دقیق آن فقط در یک replication track جداگانه و با هشدار leakage گزارش شود.
- معیارهای recording-level و window-level در جدول‌های جدا باشند.
- یک نتیجه‌ی 93% فقط وقتی «بازسازی شد» نامیده شود که split، unit of analysis، feature set و metric دقیقاً کنار عدد ثبت شوند.

## اولویت اجرای پروژه
1. از feature MATهای baseline فعلی، P1 و S1 را برای gamma Statistical+PSD + NN اجرا کنیم.
2. معماری NN را به‌عنوان فرض ثبت کنیم؛ مدل فعلی `fitcnet([10 10], relu)` فقط یک baseline است، نه تنظیم مقاله.
3. سپس پنجره‌های 6s/4s و dDTF را اضافه کنیم و P1/P2/S1 را جداگانه بسنجیم.
4. در نهایت مسیر Theta Connectivity+Statistical + DT را مستقل بازسازی کنیم.

## نکته‌ی گزارش
اگر P1/P2 به 93% نزدیک شوند اما S1 پایین‌تر بماند، این اختلاف به معنی خطای کدنویسی به‌تنهایی نیست؛ ممکن است ناشی از تفاوت واحد نمونه‌گیری و وابستگی recording/windowهای یک subject باشد. هر دو نتیجه باید شفاف گزارش شوند.
