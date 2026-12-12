# تحلیل مقاله‌ی مرجع NCIM 2025

## مشخصات
Hasan, M. Z., Islam Hamzah, A., Muktadi, M. T., & Fazlul Karim Khondakar, M. (2025). **A Comparative Analysis on Different Feature Extraction Techniques for EEG-based Mental Workload Classification.** NCIM 2025. DOI: [10.1109/NCIM65934.2025.11159948](https://doi.org/10.1109/NCIM65934.2025.11159948). متن کامل: [ResearchGate](https://www.researchgate.net/publication/395610017_A_Comparative_Analysis_on_Different_Feature_Extraction_Techniques_for_EEG-based_Mental_Workload_Classification).

## داده
- STEW، 48 شرکت‌کننده‌ی مرد، 14 کانال Emotiv EPOC، نرخ 128 Hz.
- `lo`: 150 ثانیه‌ی بدون task؛ `hi`: 150 ثانیه‌ی پایانی SIMKAP multitasking.
- 96 recording در مجموع.

## پیش‌پردازش گزارش‌شده
1. FIR band-pass: 0.5–45 Hz.
2. حذف نویز برق 50 Hz با CleanLine در EEGLAB.
3. Common Average Reference (CAR).
4. بررسی کانال‌های noisy/bad و در صورت لزوم interpolation.
5. ASR و/یا manual rejection.
6. ICA برای حذف آرتیفکت‌های عضلانی و چشمی.

نسخه‌ی فعلی پروژه همه‌ی این مراحل را اجرا نمی‌کند؛ CleanLine، مدیریت کانال خراب، ASR/manual rejection و حذف muscle IC هنوز با مقاله همسان نشده‌اند.

## استخراج ویژگی

### dDTF / اتصال مؤثر
- direct Directed Transfer Function (dDTF) بر پایه‌ی مدل MVAR.
- پنجره‌ی 6 ثانیه و گام 4 ثانیه؛ مقاله برای هر recording، 37 پنجره و ماتریس‌های 14×14 گزارش می‌کند.
- باندها: Delta 2–4، Theta 4–8، Alpha 8–13، Beta 13–32، Gamma 32–45 Hz.
- AUC هر اتصال با LDA و 7-fold CV محاسبه می‌شود؛ 30 اتصال برتر در هر باند (150 اتصال در Top-150) انتخاب می‌شوند.
- ابزار ذکرشده: SIFT 1.6.
- مدل MVAR با بررسی stationarity، residual whiteness، consistency، stability و AIC انتخاب می‌شود.

### Statistical + PSD
ویژگی‌های آماری: Mean، Standard Deviation، Variance، Kurtosis، Skewness، Hjorth Activity، Hjorth Mobility، Hjorth Complexity، Spectral Entropy و Differential Entropy. PSD با Welch (`pwelch`) محاسبه می‌شود. مقاله DWT چهارسطحی با موجک Daubechies-4 را نیز ذکر می‌کند.

## نتایج گزارش‌شده

| Feature combination | Model | Band / set | Accuracy |
|---|---|---|---:|
| Statistical + PSD | NN | Gamma | **93%** |
| Connectivity + Statistical | DT | Theta | **93%** |
| Connectivity + PSD | Naive Bayes | Top 150 | 89.3% |
| Connectivity only | SVM | Top 150 | 86% |
| Connectivity + PSD + Statistical | DT | Theta | 89% |
| Connectivity + PSD + Statistical | EL | Theta | 89% |

بنابراین دو مسیر مستقل به 93% رسیده‌اند: (1) Statistical+PSD/Gamma/NN و (2) Connectivity+Statistical/Theta/DT.

## ابهام‌های بازتولید
1. متن مقاله هم 70% train / 30% test و هم 7-fold CV را ذکر می‌کند، اما رابطه‌ی دقیق این دو روشن نیست.
2. subject-wise بودن split صراحتاً مشخص نشده است.
3. نحوه‌ی تبدیل 37 پنجره‌ی dDTF هر recording به feature vector نهایی روشن نیست.
4. nesting انتخاب Top-30 اتصال در هر fold کامل شرح داده نشده است.
5. hyperparameterهای مدل‌ها و معماری NN جزئیات کافی ندارند.
6. معلوم نیست ویژگی‌های آماری/PSD روی کل recording یا پنجره‌ها محاسبه شده‌اند.

این موارد نباید با حدس به‌عنوان واقعیت مقاله ثبت شوند. هر تصمیم اجرایی باید به‌عنوان فرض بازتولید مستند شود.
