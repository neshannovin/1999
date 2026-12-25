# Shavix 7.3.1 · Windows Asset Build Fix

## علت خطا

لاگ CI نشان داد Flutter هنگام ساخت Asset Bundle نمی‌تواند چند پوشه معرفی‌شده در `pubspec.yaml` را پیدا کند. این پوشه‌ها در سورس مخزن وجود نداشتند؛ از جمله بخش‌های `love-hypothesis-p1..p6`، `friends-s06e01..e03` و `big-bang-theory-s05e03..e06`. خطای `MSB8066` فقط پیام نهایی MSBuild برای شکست دستور `flutter assemble` بود.

## اصلاحات

- حذف فقط ورودی‌های پوشه‌ای ناموجود از `flutter.assets`؛ Assetهای واقعی و موجود، از جمله کاتالوگ سینما و داده‌های آفلاین `big-bang-theory-s05` و `big-bang-theory-s05e02` حفظ شدند.
- حذف مسیرهای آفلاین ناموجود `asset_index` و `asset_data` و پوسترهای محلی از رکوردهای مربوط در `assets/series/catalog.json`. مسیرهای Remote برای دریافت آنلاین حفظ شده‌اند؛ پس از بارگذاری فصل، تصویر اولین کلیپ به‌عنوان پوستر استفاده می‌شود.
- افزودن مرحله‌ی `Validate declared Flutter assets` به Windows GitHub Actions برای بررسی وجود تمام فایل‌ها و پوشه‌های Asset و فونت پیش از Build.
- افزایش نسخه به `7.3.1+21`.

## اعتبارسنجی

- YAML مربوط به `pubspec.yaml` و JSON کاتالوگ با موفقیت parse شدند.
- تمام مسیرهای Asset و فونت‌های باقی‌مانده در `pubspec.yaml` در سورس موجودند.
- Flutter SDK در محیط آماده نیست؛ بنابراین اجرای واقعی `flutter build windows` در این محیط انجام نشده و موفقیت Build ویندوز هنوز باید در GitHub Actions تأیید شود.
