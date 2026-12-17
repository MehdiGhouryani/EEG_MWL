# ممیزی فنی کد EEG_MWL

این سند دو بخش دارد: ممیزی baseline نسخه v7 و وضعیت توسعه‌های بعدی. هیچ‌یک از موارد runtime-validated محسوب نمی‌شوند مگر صریحاً با خروجی اجرای MATLAB پشتیبانی شوند.

## Baseline v7

### تقسیم داده و طبقه‌بندی
- `mwl_make_folds` هر دو recording هر subject را در یک fold نگه می‌دارد؛ ورودی‌های نامعتبر و تعداد گروه کمتر از foldها را رد می‌کند. Step1 یک regression test برای deterministic بودن split، عدم نشت subject و وجود هر دو کلاس در هر fold دارد.
- `step5_classify` foldها را برای نسخه‌های A و B مشترک می‌سازد.
- Z-score در `mwl_train_predict` فقط با آمار train انجام می‌شود.
- Step5 اکنون برای هر fold/feature-set/model یک seed ثابت و مشترک بین A/B می‌گذارد تا randomness مدل‌ها نیز paired باشد.
- انتخاب Top-150 در Step5 روی train fold انجام می‌شود.
- انتخاب بهترین ترکیب از بین 49 feature-set/model configuration روی همان CV خوش‌بینی انتخاب مدل دارد؛ برای برآورد نهایی nested CV یا test مستقل لازم است.

### ویژگی‌ها
- 770 ویژگی/recording: 5 گروه DWT × 14 کانال × 11 ویژگی.
- A4/D4/D3/D2/D1 تقریب باندهای Delta/Theta/Alpha/Beta/Gamma هستند و دقیقاً با مرزهای PSD یکسان نیستند.
- PSD از طیف کانال اصلی و entropy از سیگنال بازسازی‌شده‌ی DWT محاسبه می‌شود.
- Hjorth Activity و Variance هر دو نگه داشته شده‌اند؛ طبق تعریف متداول وابستگی کامل دارند.
- Differential entropy بر فرض Gaussian متکی است.
- `mwl_features` اکنون برای پنجره‌های flat/near-zero مقدار finite برمی‌گرداند؛ Step1 یک regression check برای این حالت دارد.

### پیش‌پردازش
- A: حذف DC، FIR 0.5–45 Hz، CAR؛ ASR خاموش.
- B: ICA/ICLabel و حذف مؤلفه‌های Eye با P(Eye) ≥ 0.5.
- CleanLine، bad-channel interpolation، ASR فعال و muscle-IC removal در pipeline فعلی وجود ندارند.
- CAR می‌تواند rank مؤثر 14 کانال را به 13 کاهش دهد؛ این نکته برای MVAR مهم است.

## توسعه‌های Steps12–16

- Step12: sensitivity split.
- Step13: SIFT order selection، MVAR fit و validation. ساختار validation اکنون با فیلدهای SIFT `PCstats.PC` و `stabilitystats.stability` خوانده می‌شود؛ whiteness pass-rate هم ذخیره می‌شود.
- Step13 preflight از `est_dispMVARParamCheck` استفاده می‌کند و rank مؤثر را log می‌کند. برای Vieira-Morf، max order با نسبت پارامتر/نمونه قبل از شروع order selection کنترل می‌شود و بازه‌ی underdetermined را fail-fast رد می‌کند.
- Step14: dDTF در 2–45Hz، ابعاد 14×14×44×37؛ `absvalsq=true` صریح است.
- Step15: 37 window rows، 770 Statistical+PSD و 980 Connectivity feature.
- Step16: چهار target، سه split track، inner 7-fold univariate LDA/AUC در outer-train، و window/recording/subject metrics جداگانه. Subject accuracy از صحت recordingهای هر فرد بعد از majority vote محاسبه می‌شود.

## ریسک‌ها و موارد باز
1. برای 14 کانال، 128Hz و 6s، نسبت SIFT `M²p/(N×trials)` برای p=1 برابر 0.255 و برای p=20 برابر 5.104 است. روش unconstrained در این شرایط هشدار شدید می‌دهد؛ regularized estimator باید آزمایش شود.
2. CAR ممکن است rank را به 13 کاهش دهد؛ پایداری و تفسیر 14-channel MVAR باید runtime بررسی شود.
3. Algorithm، taper، normalization، order range، `absvalsq=true` و میانگین فرکانسی هر باند فرض‌های اجرایی‌اند و همه‌ی آن‌ها در مقاله مشخص نشده‌اند.
4. Step16 هنوز outer 70/30 paper-style و nested hyperparameter tuning ندارد.
5. MATLAB/SIFT runtime tests و تولید Accuracy جدید هنوز انجام نشده‌اند.

## وضعیت اجرای واقعی
MATLAB و Octave در محیط توسعه‌ی فعلی موجود نیستند؛ بنابراین تست syntax/runtime، EEGLAB/SIFT integration و Accuracy جدید تأیید نشده‌اند. baseline آرشیوی فقط مرجع مقایسه است، نه اجرای تازه.

## کنترل‌های خودکار

- GitHub Actions در `.github/workflows/static-audit.yml`، اسکریپت `tools/audit_repo.py` را روی push و pull request اجرا می‌کند.
- ممیزی ایستا قرارداد 37 پنجره، ساختار خروجی validation در SIFT، schema خلاصه‌ی preprocessing، هویت cacheها، بازه‌ی Orderهای 1 تا 3، نسبت پارامتر به نمونه، ابعاد dDTF و سازگاری featureهای Step15/16 را کنترل می‌کند.
- انتخاب edge در Step16 باید فقط از outer-train و با inner 7-fold انجام شود؛ قراردادهای گزارش window/recording/subject نیز بررسی می‌شوند.
- `step1_env_test` علاوه بر بررسی محیط، تست‌های مصنوعی برای split گروهی، سیگنال flat، کنترل AR(1)/VAR(2)، ترتیب lagها و پایداری مدل دارد.
- این کنترل‌ها اجرای MATLAB، EEGLAB، ICLabel، DIPFIT یا SIFT را انجام نمی‌دهند؛ تأیید runtime همچنان لازم است.
