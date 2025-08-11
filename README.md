 🚀 Professional HTTPS Tunnel

اسکریپت حرفه‌ای تونل HTTPS با مدیریت گواهی SSL خودکار

## 📋 ویژگی‌ها

- 🔐 **تولید گواهی SSL خودکار** با استفاده از Certbot و Let's Encrypt
- 🛡️ **گواهی‌های SSL واقعی** با تمدید خودکار
- 🔄 **تمدید خودکار گواهی‌ها** قبل از انقضا
- 📊 **مانیتورینگ کامل** وضعیت تونل‌ها و لاگ‌گیری
- 🚀 **راه‌اندازی آسان** با تنظیمات مبتنی بر دامین
- 🔧 **پشتیبانی از همه توزیع‌های لینوکس**
- 🌐 **سه نوع تونل**: HTTPS، TCP، و Hybrid
- ⚙️ **تنظیمات پیشرفته** برای کاربران حرفه‌ای

## 🔗 نصب سریع

### روش اول: دانلود مستقیم
```bash
wget https://raw.githubusercontent.com/AliTabarY/HTTPS_Tunnel/main/https.sh
chmod +x https.sh
sudo ./https.sh

روش دوم: نصب یک خطی

wget -O - https://raw.githubusercontent.com/AliTabarY/HTTPS_Tunnel/main/https.sh | bash

📖 راهنمای نصب گام به گام

1️⃣ پیش‌نیازها

سرور لینوکس (Ubuntu/Debian/CentOS)
دسترسی root
دامین معتبر که به IP سرور اشاره کند
پورت‌های 80 و 443 باز باشند
2️⃣ دانلود و نصب

# دانلود اسکریپت
wget https://raw.githubusercontent.com/AliTabarY/HTTPS_Tunnel/main/https.sh

# دادن مجوز اجرا
chmod +x https.sh

# اجرای اسکریپت
sudo ./https.sh

3️⃣ تنظیمات اولیه

تنظیم دامین
: نام دامین خود را وارد کنید
IP سرور ایران
: آیپی سرور داخلی
IP سرور خارج
: آیپی سرور خارجی
پورت تونل
: پورت اصلی (معمولاً 443)
پورت‌های هدف
: پورت‌های اینباند (مثل 20502 20503)
4️⃣ شروع تونل‌ها

اسکریپت به صورت خودکار:

گواهی SSL تولید می‌کند
تونل‌ها را راه‌اندازی می‌کند
تمدید خودکار را تنظیم می‌کند
🛠️ انواع تونل

1. HTTPS Tunnel

فقط اتصالات SSL/TLS
امنیت بالا
مناسب برای ترافیک HTTPS
2. TCP Tunnel

اتصالات ساده TCP
سازگار با همه پروتکل‌ها
سرعت بالا
3. Hybrid Tunnel

تشخیص خودکار نوع اتصال
پشتیبانی از SSL و TCP
انعطاف‌پذیری بالا
📊 مدیریت سیستم

بررسی وضعیت

sudo ./https.sh
# سپس گزینه 4 را انتخاب کنید

مشاهده لاگ‌ها

sudo tail -f /var/log/https_tunnel.log

توقف تونل‌ها

sudo ./https.sh
# سپس گزینه 3 را انتخاب کنید

تمدید دستی گواهی

sudo ./https.sh
# سپس گزینه 5 را انتخاب کنید

⚙️ تنظیمات پیشرفته

تغییر پورت‌های هدف

اجرای اسکریپت
انتخاب گزینه 7 (Advanced Configuration)
انتخاب گزینه 1 (Configure Target Ports)
مدیریت گواهی‌های SSL

اجرای اسکریپت
انتخاب گزینه 7 (Advanced Configuration)
انتخاب گزینه 4 (SSL Certificate Settings)
🔧 عیب‌یابی

مشکلات رایج

گواهی SSL تولید نمی‌شود

# بررسی دامین
nslookup your-domain.com

# بررسی پورت 80
netstat -tlnp | grep :80

# اجرای دستی certbot
sudo certbot certonly --standalone -d your-domain.com

تونل متصل نمی‌شود

# بررسی پورت‌ها
netstat -tlnp | grep :443

# بررسی فایروال
sudo ufw status
sudo iptables -L

# بررسی لاگ‌ها
sudo tail -50 /var/log/https_tunnel.log

خطای مجوز

# اجرا با sudo
sudo ./https_tunnel_pro.sh

# بررسی مجوزات فایل
ls -la https_tunnel_pro.sh

📁 ساختار فایل‌ها

/etc/https_tunnel/
├── config.conf          # فایل تنظیمات
├── ssl/
│   ├── server.crt       # گواهی SSL
│   └── server.key       # کلید خصوصی
└── backup/              # پشتیبان گواهی‌ها

/var/log/
└── https_tunnel.log     # فایل لاگ

/tmp/
└── tunnel_*.log         # لاگ‌های تونل‌ها

🔄 تمدید خودکار

سیستم به صورت خودکار:

هر شب ساعت 3 گواهی‌ها را بررسی می‌کند
در صورت نزدیک بودن به انقضا، تمدید می‌کند
تونل‌ها را مجدداً راه‌اندازی می‌کند
🗑️ حذف کامل سیستم

sudo ./https_tunnel_pro.sh
# سپس گزینه 10 را انتخاب کنید

این عمل تمام فایل‌ها، تنظیمات و گواهی‌ها را حذف می‌کند.

📞 پشتیبانی

توسعه‌دهنده
: @AliTabari
مخزن گیتهاب
: 
https://github.com/AliTabarY/HTTPS_Tunnel
مسائل و باگ‌ها
: 
https://github.com/AliTabarY/HTTPS_Tunnel/issues
📄 مجوز

این پروژه تحت مجوز MIT منتشر شده است.

🤝 مشارکت

برای مشارکت در این پروژه:

Fork کنید
تغییرات خود را اعمال کنید
Pull Request ارسال کنید
⚠️ توجه
: این اسکریپت برای استفاده در محیط‌های تولید طراحی شده است. لطفاً قبل از استفاده در سرورهای مهم، ابتدا در محیط تست آزمایش کنید.


و همچنین فایل `install.sh` برای نصب سریع:

```bash
#!/bin/bash

# HTTPS Tunnel Quick Installer
# Author: @AliTabari

echo "🚀 Installing Professional HTTPS Tunnel..."

# Download the main script
wget -O https_tunnel_pro.sh https://raw.githubusercontent.com/AliTabarY/HTTPS_Tunnel/main/https.sh

# Make it executable
chmod +x https_tunnel_pro.sh

echo "✅ Installation completed!"
echo "Run with: sudo ./https.sh"

# Ask if user wants to run immediately
read -p "Do you want to run the script now? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    sudo ./https.sh
fi
