# ការណែនាំសម្រាប់ Deploy ប្រព័ន្ធ ScanIn High School (ដាច់ដោយឡែក ១០០%)

ឯកសារនេះជួយអ្នក Deploy ប្រព័ន្ធវិទ្យាល័យ (`hs_backend`, `hs_admin`, `hs_mobile`) ទៅលើ Cloud ថ្មីដាច់ដោយឡែកពី ScanIn សាកលវិទ្យាល័យ។

---

## ១. បង្កើត Telegram Bot & Secret (មុន ឬ ក្រោយ Deploy ក៏បាន)
1. ចូល Telegram ស្វែងរក **`@BotFather`** → វាយ `/newbot` ដើម្បីបង្កើត Bot ថ្មីសម្រាប់វិទ្យាល័យ។
2. បង្កើតពាក្យសម្ងាត់ Webhook ដោយខ្លួនឯងតាម Terminal៖
   ```powershell
   php -r "echo bin2hex(random_bytes(24));"
   ```
3. រក្សាទុកតម្លៃទាំង ៣ នេះសម្រាប់ដាក់ក្នុង Server Environment Variables៖
   - `TELEGRAM_BOT_TOKEN` = Token ពី `@BotFather`
   - `TELEGRAM_BOT_USERNAME` = Username របស់ Bot (គ្មាន `@`)
   - `TELEGRAM_WEBHOOK_SECRET` = កូដចៃដន្យដែលអ្នកទើបបង្កើត

---

## ២. Deploy `hs_backend` ទៅ Railway (Service ថ្មី + MySQL ថ្មី)
1. បង្កើត **New Project** លើ Railway ហើយភ្ជាប់ Database **MySQL** ថ្មី (`scan_in_highschool`)។
2. ដាក់ Root Directory ជា `hs_backend` និងកំណត់ Environment Variables៖
   - `APP_NAME="ScanIn High School"`
   - `APP_ENV=production`
   - `APP_DEBUG=false`
   - `APP_TIMEZONE=Asia/Phnom_Penh`
   - `DB_CONNECTION=mysql` (និង `DB_HOST`, `DB_PORT`, `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD` ពី Railway MySQL)
   - `TELEGRAM_BOT_TOKEN`, `TELEGRAM_BOT_USERNAME`, `TELEGRAM_WEBHOOK_SECRET`
3. បង្កើតគណនីនាយកសាលា (Master Admin) តាម Railway CLI៖
   ```powershell
   railway ssh php artisan make:admin
   ```
4. ភ្ជាប់ Telegram Webhook (រត់តែ ១ ដងគត់លើ Browser ឬ curl បន្ទាប់ពី Railway មាន Domain HTTPS)៖
   ```text
   https://api.telegram.org/bot<BOT_TOKEN>/setWebhook?url=https://<RAILWAY_DOMAIN>/api/telegram/webhook&secret_token=<TELEGRAM_WEBHOOK_SECRET>
   ```
5. កំណត់ Cron Job (រៀងរាល់ ១ នាទី ឬ ៥ នាទី) ឱ្យរត់៖
   ```bash
   php artisan schedule:run
   ```
   *(ដើម្បីឱ្យ Auto-Absent និង Telegram Digest ព្រឹក 11:15 / រសៀល 17:15 ដំណើរការស្វ័យប្រវត្តិ)*

---

## ៣. Deploy `hs_admin` + Parent Web (`/parent`) ទៅ Firebase Hosting (Project ថ្មី)
1. បង្កើត **Firebase Project ថ្មី** ដាច់ដោយឡែកនៅ Firebase Console។
2. Build Flutter Web ដោយចង្អុលទៅ Railway API ថ្មី៖
   ```powershell
   cd C:\Flutter_Project\Scan_In_App_HightSchool\hs_admin
   flutter build web --release --dart-define=API_URL=https://<RAILWAY_DOMAIN>/api
   ```
3. ភ្ជាប់ និង Deploy ទៅ Firebase Hosting (`firebase.json` មាន `Cache-Control: no-cache` និង rewrite `/parent` រួចជាស្រេច)៖
   ```powershell
   firebase use --add
   firebase deploy --only hosting
   ```
4. អាណាព្យាបាលអាចចូលប្រើដោយផ្ទាល់តាម Link៖ `https://<FIREBASE_DOMAIN>/parent`

---

## ៤. Build Mobile App (`hs_mobile`) APK ដាច់ដោយឡែក (`com.scanin.highschool`)
1. ដាក់ `google-services.json` របស់ Firebase Project ថ្មីចូល `hs_mobile/android/app/google-services.json` (បើប្រើ FCM Push)។
2. Build Release APK៖
   ```powershell
   cd C:\Flutter_Project\Scan_In_App_HightSchool\hs_mobile
   flutter build apk --release --dart-define=API_URL=https://<RAILWAY_DOMAIN>/api
   ```
3. យក File APK ពី `build/app/outputs/flutter-apk/app-release.apk` ប្តូរឈ្មោះជា `ScanInHighSchool.apk` ដើម្បីបង្ហោះលើ GitHub Releases ថ្មី។
