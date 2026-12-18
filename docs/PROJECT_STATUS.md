# وضعیت پروژه EEG_MWL

مخزن: https://github.com/MehdiGhouryani/EEG_MWL (branch: main)

## هدف
بازتولید مقاله‌ی Hasan et al. (NCIM 2025) روی STEW و بررسی افزایش واقعی Accuracy؛ بدون مخلوط کردن بازتولید paper-style با ارزیابی subject-independent.

مرجع مقاله: https://doi.org/10.1109/NCIM65934.2025.11159948

## وضعیت تحویل — ۱۹ دسامبر ۲۰۲۶

اجرای واقعی STEW مراحل ۱ تا ۹ موفق شد (۹۶ رکورد، ۱۱ تست محیط، بدون پیکربندی ناقص در Step5). سپس دو مرحلهٔ بهینه‌سازی اجرا شدند. نسخهٔ منتخب برای تحویل `run_optimize(2)` است؛ بهینه‌سازی بیشتر متوقف شده است.

| پروتکل | دقت نهایی |
|---|---:|
| Holdout با جداسازی افراد (۲۴ از ۲۸ رکورد) | 85.714% |
| Nested CV، مدل منتخب | 81.250% |
| Nested CV، Vote3 (تحلیل ثانویه) | 82.083% |

خلاصهٔ واقعی از متن ارسالی کاربر در [results/final](../results/final/README.md) ثبت شده است. [تست کامل MATLAB و بهینه‌سازی](https://github.com/MehdiGhouryani/EEG_MWL/actions/runs/50352373518) نیز روی دادهٔ مصنوعی موفق شد.

مسیر پژوهشی SIFT/dDTF در ادامهٔ این سند حفظ شده است. جزو نتیجهٔ تحویلی نیست.

## سابقهٔ پیاده‌سازی و مسیر پژوهشی اختیاری
- **نسخه‌ی پایه v7:** Steps1–11 و توابع مشترک در مخزن وجود دارند؛ `run_all.m` فقط Steps1–9 را اجرا می‌کند.
- **Step12:** تحلیل حساسیت split در سطح recording در برابر subject.
- **Feature boundary fix:** مرز 45Hz در PSD باند Gamma اکنون inclusive است و با Step15/dDTF هماهنگ شده؛ Step1 تست اختصاصی برای این bin دارد.
- **Step13a:** آزمایش pilot مستقل Group Lasso ADMM برای پیش‌بینی خارج از نمونه؛ دقیقاً دو subject، هر دو condition، نسخه‌های A/B، 9 پنجره‌ی منتخبِ غیرهم‌پوشان از 37 پنجره، Orderهای 1–3 و split زمانی 80/20؛ پنجره‌ها درون recordingهای یکسان قرار دارند و تکرار مستقل recording-level نیستند. transform فقط روی train fit می‌شود؛ همگرایی primal/dual و پایداری companion matrix کنترل می‌شوند؛ زمان تغییر preprocessing cache و SIFT config tag در raw CSV ثبت می‌شوند. خطای preprocessing هر پنجره به‌صورت failure همان پنجره ثبت می‌شود و نام خروجی بر اساس پیکربندی pilot یکتا است. Step1 کنترل مصنوعی VAR(2) غیرمتقارن برای کشف transpose اشتباه ضرایب و جابه‌جایی ترتیب lagها دارد. تعداد نقاط زمانی رگرسیون پس از lag loss و نسبت ضرایب dense VAR به نقاط زمانی train ثبت می‌شود؛ برای p=1/2/3 حدود 0.320/0.641/0.962 است. این نسبت، تعداد سطرهای اسکالر ماتریس بلوکی ADMM نیست و sparsity مؤثر را لحاظ نمی‌کند. نرخ همگرایی فقط از اجرای واقعی Solver و نرخ پایداری فقط از مدل‌های همگرا محاسبه می‌شود؛ نرخ score نسبت به کل تلاش‌هاست. Summary حتی در صورت نبود fit معتبر نیز ساخته می‌شود و تعداد تلاش‌ها، همگرایی، پایداری، موارد ناپایدار و شکست‌ها را گزارش می‌کند؛ NRMSE فقط برای fitهای معتبر محاسبه می‌شود. Summaryهای Step13a به تفکیک subject گزارش می‌شوند تا تفاوت فردی پنهان نشود. این diagnostic فقط با config صریح Group Lasso (ADMM) و range برابر 1–3 اجرا می‌شود؛ AIC و fit نهایی Step13 را تغییر نمی‌دهد. Step3 ستون canonical `Condition` می‌نویسد و Step13/13a برای summaryهای قدیمی `Cond` را نیز می‌پذیرند.
- **Step13:** SIFT MVAR model-order selection، fit و validation با whiteness/consistency/stability؛ دارای preflight نسبت پارامتر به داده، ثبت rank مؤثر و توقف Vieira-Morf در صورت ratio بالاتر از 1. ratio بالاتر از 0.1 همچنان هشدار کیفیت است؛ p=3 در پنجره 6s نسبت≈0.766 دارد و باید با Group Lasso ADMM مقایسه شود.
- **Step14:** استخراج dDTF در 2–45 Hz و ذخیره‌ی 37 ماتریس 14×14 در هر recording/version.
- **Step15:** ساخت ویژگی‌های 37 پنجره؛ 770 ویژگی Statistical+PSD و 980 ویژگی Connectivity.
- **Step16:** چهار target طبقه‌بندی؛ انتخاب Top-30 هر باند با inner 7-fold univariate LDA/AUC در outer-train؛ گزارش window-level، recording-level و subject-level accuracy/variability.
- Steps12–16 خارج از `run_all.m` هستند و باید طبق `docs/RUN_GUIDE.md` جداگانه اجرا شوند.

**وضعیت اجرای مسیر پژوهشی:** هیچ‌یک از Steps12–16 در این محیط MATLAB/SIFT runtime-tested نشده‌اند. وجود کد به معنی اجرای موفق، تأیید API یا دستیابی به Accuracy جدید نیست. هیچ Accuracy جدیدی برای این مراحل ادعا نمی‌شود.

## خط پایه‌ی موجود — نتایج آرشیوی قبلی
STEW: 48 سوژه، 96 recording، 14 کانال، 128 Hz، 19,200 نمونه در هر recording.

| معیار | نسخه A | نسخه B |
|---|---:|---:|
| بهترین پیکربندی | all + SVM | all + LDA |
| Accuracy بهترین پیکربندی | 76.875% | 75.000% |
| میانگین 49 پیکربندی | 67.35% | 64.82% |

نزدیک‌ترین مسیر آرشیوی به هدف Statistical+PSD/Gamma/NN در v7:
- A: 69.7917%
- B: 70.0000%

مقاله دو مسیر 93% گزارش می‌کند:
- Statistical+PSD / Gamma / NN: 93%
- Connectivity+Statistical / Theta / DT: 93%

این اعداد مقایسه‌ی مستقیم و هم‌پروتکل نیستند؛ نتایج baseline از CSV/log آرشیوی‌اند و اجرای مجدد محسوب نمی‌شوند. جزئیات در `results/baseline/`.

## ریسک‌های علمی و فنی که باید پیش از تفسیر dDTF حل شوند

### 1. تعداد پارامترهای MVAR در پنجره‌ی 6 ثانیه
برای 14 کانال و 128 Hz، هر پنجره 768 نمونه دارد. معیار preflight خود SIFT نسبت تعداد پارامترهای AR به داده را به‌صورت زیر محاسبه می‌کند:

`ratio = (M^2 × p) / (windowSamples × trials)`

برای M=14 و یک trial:
- p=1: ratio ≈ 0.255
- p=3: ratio ≈ 0.766
- p=20: ratio ≈ 5.104

در SIFT، برای روش unconstrained نسبت باید حداکثر 1 باشد و برای نتیجه‌ی بهتر کمتر از 0.1 توصیه می‌شود. بنابراین بازه‌ی فعلی 1–20 با Vieira-Morf یک فرض پرریسک است؛ preflight هشدار می‌دهد، اما این هشدار به‌تنهایی fit را معتبر نمی‌کند. باید regularization، order range و diagnostics با داده‌ی واقعی آزمایش شوند.

### 2. Rank deficiency ناشی از Common Average Reference
پیش‌پردازش A/B از CAR استفاده می‌کند. CAR در حالت معمول rank کانال‌ها را یک واحد کاهش می‌دهد؛ بنابراین 14 سیگنال مرجع‌گذاری‌شده ممکن است rank مؤثر 13 داشته باشند. Step13 این مقدار را ثبت و هشدار می‌دهد. پایداری تخمین 14-channel MVAR و تفسیر اتصالات جهت‌دار باید بررسی شود؛ نباید بدون آزمایش فرض کرد که مدل 14 متغیر مستقل دارد.

### 3. فرض‌های بازتولید
- Vieira-Morf، Hamming taper، detrend و normalization تنظیمات اجرایی فعلی‌اند؛ مقاله همه‌ی آن‌ها را مشخص نکرده است.
- SIFT connectivity با `absvalsq=true` اجرا می‌شود؛ خروجی squared modulus است.
- Step15 dDTF را با میانگین فرکانس‌های داخل هر باند خلاصه می‌کند؛ این یک فرض اجرایی است.
- قطر ماتریس Connectivity ذخیره می‌شود، اما در انتخاب Top-30 حذف می‌شود.
- Step16 انتخاب edge را با inner 7-fold univariate LDA/AUC در outer-train انجام می‌دهد. این روش از leakage جلوگیری می‌کند، ولی باید با متن کامل مقاله و واحد نمونه‌گیری classifier تطبیق داده شود.

## پروتکل‌های ارزیابی
- `window_7fold`: پنجره‌ها به‌صورت تصادفی تقسیم می‌شوند؛ پنجره‌های هم‌پوشان یک recording ممکن است در دو سمت split قرار بگیرند. فقط diagnostic/paper interpretation است.
- `recording_grouped_7fold`: همه‌ی پنجره‌های یک recording در یک fold هستند؛ دو condition یک subject ممکن است جدا شوند.
- `subject_grouped_7fold`: هر دو recording و تمام پنجره‌های subject در یک fold می‌مانند.
- Step16 هم window metrics و هم majority-vote recording metrics را گزارش می‌کند. نام subject-grouped به split اشاره دارد؛ metric همچنان در سطح پنجره یا recording محاسبه می‌شود.
- پروتکل outer 70/30 مقاله هنوز در Step16 پیاده‌سازی نشده است؛ ابهام 70/30 و 7-fold در `docs/PAPER_PROTOCOL_REPRODUCTION.md` ثبت شده است.

## محدودیت‌های اجرا
مراحل پایه و دو مرحلهٔ بهینه‌سازی روی STEW واقعی اجرا شده‌اند. مسیر SIFT/dDTF به‌صورت مستقل هنوز نیاز به اعتبارسنجی دارد.

## پیشنهادهای پژوهشی اختیاری برای توسعهٔ آینده
این موارد شرط تحویل فعلی نیستند.
1. اعتبارسنجی مستقل روی افراد جدید.
2. اجرای Step13a روی دو subject و بررسی خروجی OOS برای p=1–3؛ اگر بهترین Order روی مرز بازه باشد، دامنه‌ی بعدی باید گسترش یابد.
3. اجرای Step13 و تأیید رفتار guard جدید برای Vieira-Morf؛ order با ratio بالاتر از 1 دیگر fit نمی‌شود.
4. اجرای SIFT preflight و آزمایش MVAR با rank و parameter-ratio گزارش‌شده؛ مقایسه‌ی estimatorهای regularized در برابر Vieira-Morf.
5. تأیید ساختارهای validation و شکل/زمان‌بندی خروجی dDTF در SIFT نصب‌شده.
6. اجرای Steps14–16 و بررسی ابعاد، feature maps، inner LDA AUC و recording aggregation.
7. افزودن outer 70/30 paper-style و nested model tuning.
8. گزارش جداگانه‌ی paper-style و subject-independent، همراه با uncertainty در سطح subject.

## اسناد مرتبط
- راهنمای اجرا: `docs/RUN_GUIDE.md`
- پروتکل مقاله: `docs/PAPER_PROTOCOL_REPRODUCTION.md`
- طرح SIFT/dDTF: `docs/SIFT_DDTF_IMPLEMENTATION_NOTES.md`
- نقشه‌ی راه: `docs/EXPERIMENT_ROADMAP.md`
- ممیزی فنی و تست‌های خودکار: `docs/IMPLEMENTATION_AUDIT.md`
- مرور ادبیات: `docs/LITERATURE_REVIEW.md`
