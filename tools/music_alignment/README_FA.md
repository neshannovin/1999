# همگام‌سازی دقیق واژه‌های موسیقی Shavix

این ابزار برای هر یک از ۳۷ فایل صوتی واقعی، زمان شروع و پایان تک‌تک واژه‌های متن کاتالوگ را با **Forced Alignment** استخراج می‌کند. زمان‌های حدسی به‌عنوان زمان دقیق ثبت نمی‌شوند.

## پیش‌نیازها

- Python 3.10 یا 3.11
- FFmpeg در PATH
- فایل `musics.zip` که شامل ۳۷ آهنگ کامل است
- PyTorch و WhisperX؛ برای پردازش سریع‌تر GPU انویدیا پیشنهاد می‌شود. پردازش CPU نیز ممکن است، اما کندتر است.

```bash
python -m venv .venv
# Windows:
.venv\\Scripts\\activate
# Linux/macOS:
source .venv/bin/activate

pip install -r tools/music_alignment/requirements.txt
```

## بررسی تطبیق ۳۷ فایل صوتی با کاتالوگ

```bash
python tools/music_alignment/verify_audio.py --audio-zip /path/to/musics.zip
```

این مرحله نام فایل‌ها و مدت‌زمان هر ضبط کامل را با `catalog.json` مقایسه می‌کند.

## اجرا از ریشه پروژه

```bash
python tools/music_alignment/align_music.py --audio-zip /path/to/musics.zip
```

فقط یک آهنگ:

```bash
python tools/music_alignment/align_music.py --audio-zip /path/to/musics.zip --track photograph
```

برای پردازش دوباره:

```bash
python tools/music_alignment/align_music.py --audio-zip /path/to/musics.zip --force
```

## خروجی

- `assets/music/catalog.json`: هر خط شامل آرایه `words` با متن اصلی، `start`، `end` و `confidence` می‌شود.
- `assets/music/alignment_report.json`: درصد پوشش و کلمات همگام‌نشده را ثبت می‌کند.
- فقط پوشش حداقل ۹۷٪ از واژه‌های تطبیق‌یافته با اطمینان حداقل ۰٫۵۵ با وضعیت `forced` علامت‌گذاری می‌شود.
- واژه‌های بدون تطبیق، زمان ساختگی نمی‌گیرند و برای بازبینی باقی می‌مانند.

## زبان‌ها

- آهنگ انگلیسی: مدل هم‌ترازسازی انگلیسی WhisperX.
- آهنگ فارسی: مدل فارسی `jonatasgrosman/wav2vec2-large-xlsr-53-persian`.
- آهنگ ترکیبی: به‌صورت پیش‌فرض فارسی؛ در صورت غالب‌بودن انگلیسی از `--mixed-language en` استفاده کن.

## نکته کیفیت

آواز، هم‌خوانی، کشش هجایی و رپ سریع می‌توانند Forced Alignment را دچار خطا کنند. درصد پوشش به‌تنهایی تضمین کیفیت شنیداری نیست؛ گزارش باید بازبینی شود و برای آهنگ‌های کم‌اطمینان، زمان‌بندی دستی اصلاح شود.
