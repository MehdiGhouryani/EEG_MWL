# ممیزی فنی اولیه کد v7

این یادداشت از خواندن مستقیم فایل‌های MATLAB بسته‌ی v7 تهیه شده است؛ هنوز نتیجه‌ی اجرای MATLAB نیست.

## تقسیم داده و طبقه‌بندی
- `mwl_make_folds` هر دو recording هر سوژه را در یک fold قرار می‌دهد؛ هر تکرار با seed متفاوت و قابل بازتولید ساخته می‌شود.
- `step5_classify` foldها را برای نسخه‌های A و B مشترک نگه می‌دارد.
- Z-score در `mwl_train_predict` فقط از میانگین و انحراف معیار train استفاده می‌کند.
- انتخاب Top-150 با AUC فقط روی train هر fold انجام می‌شود؛ این کار از ورود labelهای test به انتخاب ویژگی جلوگیری می‌کند.
- با این حال، مدل‌ها در این نسخه عمدتاً با تنظیمات ثابت آموزش داده می‌شوند؛ nested hyperparameter tuning وجود ندارد.
- انتخاب بهترین ترکیب از بین 49 feature-set/model configuration روی همان CV می‌تواند خوش‌بینی ناشی از انتخاب بهترین نتیجه ایجاد کند. برای ادعای عملکرد نهایی باید nested CV یا test set مستقل استفاده شود.

## ویژگی‌ها
- خروجی 770 ویژگی برای هر recording است: 5 گروه DWT × 14 کانال × 11 ویژگی.
- A4/D4/D3/D2/D1 به‌عنوان Delta/Theta/Alpha/Beta/Gamma نام‌گذاری شده‌اند؛ این باندهای موجکی تقریبی‌اند و با مرزهای PSD (2–4، 4–8، 8–13، 13–32، 32–45 Hz) انطباق دقیق ندارند.
- ویژگی PSD هر باند از طیف کل کانال محاسبه می‌شود، درحالی‌که entropy روی سیگنال بازسازی‌شده‌ی DWT همان سطح محاسبه می‌شود. این دو باید در بازتولید مقاله جداگانه و شفاف مشخص شوند.
- Hjorth Activity و Variance هر دو در vector هستند؛ چون Activity در تعریف متداول برابر variance است، دو ستون تکراری/کاملاً وابسته وجود دارد.
- Differential entropy با فرض توزیع Gaussian از variance محاسبه می‌شود؛ این فرض باید در مستندات feature extraction ذکر شود.

## پیش‌پردازش
- Version A: حذف DC، band-pass 0.5–45 Hz، CAR؛ ASR در config خاموش است.
- Version B: ICA روی داده‌ی Version A با 13 مؤلفه و ICLabel؛ حذف مؤلفه‌هایی که P(Eye) ≥ 0.5 است.
- در pipeline فعلی CleanLine، bad-channel interpolation، ASR فعال، و حذف جداگانه‌ی muscle IC وجود ندارد.
- ICA/ICLabel به‌صورت recording-wise اجرا می‌شود؛ این مرحله از label استفاده نمی‌کند، اما باید هنگام مقایسه با مقاله به‌عنوان preprocessing مستقل ثبت شود.

## اولویت اصلاح
1. تکمیل انتقال و اجرای self-test.
2. تثبیت baseline روی subject-wise CV.
3. افزودن pipeline Statistical+PSD مقاله به‌صورت جداگانه از DWT.
4. پیاده‌سازی dDTF و انتخاب Top-30 در هر باند، فقط داخل train fold.
5. nested model/feature selection و گزارش CI در سطح subject.
