# نقشه‌ی راه بازتولید مقاله و افزایش Accuracy

## اصل تصمیم‌گیری
هدف بازتولید نتایج مقاله‌ی NCIM 2025 است، اما Accuracy فقط وقتی معتبر است که split، unit of analysis، feature set، model و معیار گزارش‌شده مشخص باشند. دو مسیر مستقل نگه داشته می‌شوند:

- **Track P — Paper-style replication:** نزدیک شدن به split و feature pipeline مقاله با فرض‌های مبهمِ مستند.
- **Track S — Subject-independent benchmark:** همه‌ی recordingها و پنجره‌های هر subject در یک fold؛ معیار اصلی تعمیم به افراد دیده‌نشده.

## وضعیت فازها

### Phase 0 — Baseline v7
- 35 فایل MATLAB نسخه v7 از آرشیو اصلی منتقل شده‌اند.
- Baseline آرشیوی: A/all/SVM=76.875% و B/all/LDA=75.000%.
- این اعداد از CSV/log قبلی‌اند؛ اجرای مجدد در محیط فعلی نیستند.

### Phase 1 — پروتکل و ویژگی‌ها
- ابهام‌های 70/30 و 7-fold در `PAPER_PROTOCOL_REPRODUCTION.md` ثبت شده‌اند.
- Step15 ویژگی‌های پنجره‌ای Statistical+PSD و Connectivity را می‌سازد.
- فرض‌های DWT/PSD و میانگین dDTF در هر باند مستند شده‌اند.

### Phase 2 — dDTF/SIFT
- **کدنویسی شده:** Step13a pilot برای OOS prediction با Group Lasso ADMM؛ train-only normalization/detrending، candidate orders 1–3، ثبت lambda و primal/dual convergence diagnostics. این diagnostic جدا از paper protocol است.
- **کدنویسی شده:** Step13 MVAR model-order selection، fit و validation.
- **کدنویسی شده:** Step14 dDTF 2–45Hz و کنترل ابعاد 14×14×44×37.
- **کدنویسی شده:** Step15 ساخت 37 ردیف پنجره‌ای شامل 770 Statistical+PSD و 980 Connectivity features.
- **ریسک باز:** 14 کانال، CAR و پنجره‌ی 6s نسبت پارامتر به داده‌ی بالایی برای VAR بدون regularization دارند؛ Step13 preflight و rank را ثبت می‌کند، اما اجرای واقعی باید feasibility را تعیین کند.
- **ریسک باز:** APIهای SIFT و diagnostics هنوز در MATLAB/SIFT 1.6 اجرا نشده‌اند.

### Phase 3 — انتخاب اتصال و طبقه‌بندی
- **کدنویسی شده:** Step16 چهار target مقاله/مقایسه را اجرا می‌کند.
- **کدنویسی شده:** انتخاب Top-30 هر باند با inner 7-fold univariate LDA/AUC داخل outer-train؛ نتایج edge selection در CSV ذخیره می‌شوند.
- **کدنویسی شده:** سه track window-random، recording-grouped و subject-grouped.
- **کدنویسی شده:** معیارهای window-level و recording-level پس از majority vote جداگانه ذخیره می‌شوند.
- **باقی‌مانده:** outer 70/30 paper-style holdout، nested hyperparameter tuning و uncertainty/CI در سطح subject.

### Phase 4 — اجرای واقعی و اعتبارسنجی
1. اجرای `step1_env_test`, `run_selftest`, `smoke_test_v7`.
2. نصب/تأیید نسخه‌ی SIFT و اجرای Step13a روی دو subject؛ بررسی NRMSE، بهبود نسبت به baseline و همگرایی ADMM.
3. اجرای Step13 روی چند recording آزمایشی.
4. بررسی parameter ratio، rank مؤثر، whiteness، consistency و stability.
5. تأیید تعداد 37 پنجره، فرکانس‌ها و ابعاد dDTF.
6. اجرای Steps15–16 و بررسی feature maps، AUC ranking و recording aggregation.
7. رفع خطاها و ذخیره‌ی نتایج با tag/config ثابت.

### Phase 5 — بازسازی کامل پروتکل مقاله
1. اجرای 70/30 outer split؛ inner 7-fold فقط روی training set.
2. بازسازی دو مسیر هدف 93%: Statistical+PSD/Gamma/NN و Connectivity+Statistical/Theta/DT.
3. ثبت دقیق unit of analysis و تفاوت window vs recording.
4. مقایسه‌ی paper-style با subject-grouped، بدون ادغام دو نتیجه.

### Phase 6 — بهبود فراتر از مقاله
پس از تثبیت baseline مقاله: regularized connectivity، relative/log band power، ratios، wavelet packet، entropy، graph features و ensembleها. هر بهبود با ablation، nested evaluation و subject-grouped benchmark سنجیده شود.

## معیار پذیرش هر تغییر
- اجرای موفق و log قابل ردیابی.
- seed و config ثابت.
- تمام preprocessing، scaling، edge selection و tuning فقط با train data fit شوند.
- هیچ test label یا test statistic در انتخاب ویژگی دخالت نکند.
- خروجی خام و summary ذخیره شود.
- window-level و recording-level metrics جدا باشند.
- هیچ Accuracy جدیدی بدون اجرای واقعی و فایل خروجی ثبت نشود.

## اولویت فعلی
**اولویت 1: MVAR feasibility و runtime validation.** پیش از دنبال کردن Accuracy، باید معلوم شود 14-channel MVAR در 6s با estimator انتخابی قابل تخمین و پایدار است. اگر نه، باید regularization یا تغییر مدل با عنوان deviation از مقاله آزمایش شود.
