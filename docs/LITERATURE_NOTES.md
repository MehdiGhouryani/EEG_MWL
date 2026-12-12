# یادداشت‌های ادبیات مرتبط با افزایش دقت روی STEW

## 1. مقاله‌ی هدف — NCIM 2025
Hasan et al., *A Comparative Analysis on Different Feature Extraction Techniques for EEG-based Mental Workload Classification*. [DOI](https://doi.org/10.1109/NCIM65934.2025.11159948). دو ترکیب به 93% رسیده‌اند: Statistical+PSD/Gamma/NN و Connectivity+Statistical/Theta/DT. dDTF، 6s/4s windows، و Top-30 connections per band از اجزای کلیدی هستند.

## 2. خطر subject leakage در STEW — مرور نظام‌مند 2025
*Machine learning performance in EEG-based mental workload classification across task types*. [Full text](https://pmc.ncbi.nlm.nih.gov/articles/PMC12477150/).
- در STEW برای هر شرکت‌کننده یک بلوک استراحت و یک بلوک task وجود دارد و هر کدام یک برچسب MWL دارند.
- اگر داده‌ی یک فرد بین train و test پخش شود، مدل ممکن است هویت فرد را یاد بگیرد و از آن برای پیش‌بینی برچسب استفاده کند.
- کاربرد: حفظ subject-wise split برای ارزیابی تعمیم به افراد دیده‌نشده ضروری است.

## 3. Wavelet و تعمیم بین‌سوژه‌ای — 2026
Abinaya & Dinakaran, *Wavelet-based mental workload classification with rapid personalization outperforms deep learning in cross-subject electroencephalography analysis*, Biomedical Signal Processing and Control 126, 110812. [DOI](https://doi.org/10.1016/j.bspc.2026.110812).
- روی 45 سوژه‌ی STEW و strict LOSO، wavelet time-frequency به 78.8%، Fourier به 75.5% و ترکیب آن‌ها به 78.7% رسید.
- XGBoost برابر 81.4% گزارش شد؛ CNN و BiLSTM در این تنظیم داده‌ی محدود ضعیف‌تر بودند.
- 2 دقیقه calibration اختصاصی سوژه دقت را به 86.5% رساند.
- نویسندگان می‌گویند random split می‌تواند دقت cross-subject را 13 تا 17 واحد درصد بیش‌برآورد کند.
- کاربرد: 93% در subject-independent بسیار دشوارتر از paper-style split است؛ این دو پروتکل باید جداگانه گزارش شوند.

## 4. دقت 97.1% با MSST و attention
*Multivariate Synchrosqueezing Transform and Time-Frequency Attention for Mental Workload Classification From EEG Signals*, Scientific Reports. [Full text](https://www.nature.com/articles/s41598-025-34783-w).
- روش: MSST، CNN با TFAN، SDA و SVM؛ Accuracy گزارش‌شده برای STEW برابر 97.1%.
- مقاله ارزیابی با پروتکل واقع‌گرایانه‌تر مانند LOSO را به‌عنوان کار آینده مطرح می‌کند.
- کاربرد: این 97.1% را نباید شاهد عملکرد subject-independent تلقی کرد؛ فقط منبع ایده برای توسعه‌ی بعدی است.
