# وقتي | Waqti

[العربية](#العربية) · [English](#english)

---

## العربية

وقتي تطبيق إنتاجية عربي باتجاه RTL يجمع مؤقت بومودورو ومواقيت الصلاة في واجهة واحدة. يعمل دون حساب، ويحفظ إعداداتك على جهازك.

### المزايا

- مؤقت للعمل والاستراحة القصيرة والطويلة مع إعداد مدد الجلسات وعدد الدورات.
- استعادة حالة المؤقت من الوقت المحفوظ عند إعادة فتح التطبيق؛ لا يعمل المؤقت في الخلفية بعد إغلاق التطبيق.
- مواقيت الصلاة حسب موقعك أو المدينة المختارة، مع تحديث عبر الإنترنت وتخزين محلي للاستخدام دون اتصال.
- تنبيهات صوتية عربية مسجلة للمؤقت والصلوات، مع التحكم في مستوى الصوت.
- إشعارات داخل التطبيق وإشعارات المتصفح عندما يكون التطبيق مفتوحًا. لا يوفّر المشروع حاليًا تنبيهات خلفية عبر Web Push.
- تثبيت كتطبيق PWA والعمل دون اتصال بعد تخزين ملفات التطبيق الأساسية.
- مظهر فاتح وداكن، وألوان قابلة للتخصيص، ودعم إعداد تقليل الحركة.
- حفظ الإعدادات ومواقيت الصلاة محليًا في المتصفح.

### التقنيات

- React 19 وTypeScript
- Vite 8
- Tailwind CSS 4
- Lucide React
- Service Worker وWeb App Manifest لدعم PWA
- LocalStorage للإعدادات والحالة المحفوظة

### التشغيل المحلي

يتطلب Node.js وnpm.

~~~bash
npm install
npm run dev
~~~

### أوامر المشروع

~~~bash
npm run dev      # تشغيل خادم التطوير
npm run build    # فحص TypeScript وبناء نسخة الإنتاج
npm run lint     # فحص ESLint
npm run preview  # معاينة نسخة الإنتاج محليًا
~~~

### التثبيت والعمل دون اتصال

يحتاج تثبيت PWA إلى HTTPS، باستثناء <code>localhost</code> للتطوير. استخدم خيار التثبيت في المتصفح على Android أو الكمبيوتر عندما يكون متاحًا. على iPhone وiPad افتح الموقع في Safari، ثم اختر «مشاركة» وبعدها «إضافة إلى الشاشة الرئيسية».

يخزن Service Worker ملفات الواجهة الأساسية، ويحاول تخزين الأصول الاختيارية مثل التسجيلات الصوتية. مواقيت الصلاة المحفوظة والحسابات المحلية تبقى متاحة دون اتصال؛ أما جلب جدول محدث من الإنترنت فيحتاج إلى اتصال. لا يواصل JavaScript تشغيل المؤقت بعد إغلاق التطبيق، وتُستعاد الحالة عند فتحه مجددًا اعتمادًا على الوقت المحفوظ.

### البيانات والخصوصية

لا يتطلب وقتي حسابًا أو خادما خاصًا. تحفظ الإعدادات والكاش محليًا في المتصفح. عند تحديث مواقيت الصلاة عبر الإنترنت، تُرسل إحداثيات الموقع وطريقة الحساب إلى خدمة AlAdhan API.

### الخطوط والتراخيص

- يستخدم المشروع خط **Thmanyah Sans**؛ راجع [الترخيص الرسمي للخط](https://font.thmanyah.com/licenses) قبل استخدام ملفات الخط أو إعادة توزيعها.
- يتضمن المستودع نسخة من نص [ترخيص Apache 2.0](public/licenses/Apache-2.0.txt)، ويمكن قراءة [النص الرسمي](https://www.apache.org/licenses/LICENSE-2.0).
- ملف Apache المرفق ليس ملف ترخيص عامًا لجذر المشروع؛ لا يوجد حاليًا ملف <code>LICENSE</code> في جذر المستودع يحدد ترخيصًا موحدًا لكود المشروع وجميع أصوله.

---

## English

Waqti is an Arabic-first, right-to-left productivity app that brings a Pomodoro timer and prayer times together. It requires no account and keeps settings on the user's device.

### Features

- Work, short-break, and long-break sessions with configurable durations and cycle counts.
- Restores timer state from saved timestamps when the app is reopened; the timer does not run in the background after the app is closed.
- Prayer times based on device location or a manually selected city, with online refresh and local caching for offline use.
- Arabic recorded alerts for timer sessions and individual prayers, with adjustable volume.
- In-app and browser notifications while the app is open. Background Web Push notifications are not currently provided.
- Installable PWA support and offline access after the app shell has been cached.
- Light and dark themes, customizable accent colors, and reduced-motion support.
- Local browser storage for settings and cached prayer times.

### Tech stack

- React 19 and TypeScript
- Vite 8
- Tailwind CSS 4
- Lucide React
- Service Worker and Web App Manifest for PWA support
- LocalStorage for settings and saved state

### Run locally

Node.js and npm are required.

~~~bash
npm install
npm run dev
~~~

### Project scripts

~~~bash
npm run dev      # Start the development server
npm run build    # Type-check and create a production build
npm run lint     # Run ESLint
npm run preview  # Preview the production build locally
~~~

### Installation and offline use

PWA installation requires HTTPS, except for <code>localhost</code> during development. Use the browser's install option on Android or desktop when available. On iPhone and iPad, open the site in Safari, tap **Share**, then choose **Add to Home Screen**.

The service worker caches the core app files and attempts to cache optional assets such as alert recordings. Cached prayer times and local calculations remain available offline; fetching an updated schedule requires an internet connection. JavaScript cannot keep the timer running after the app is closed, so the saved timestamp is used to restore its state when the app is opened again.

### Data and privacy

Waqti does not require an account or a dedicated backend. Settings and cache are stored locally in the browser. When prayer times are refreshed online, the selected coordinates and calculation method are sent to the AlAdhan API.

### Fonts and licensing

- The app uses **Thmanyah Sans**. Review the [font's official license](https://font.thmanyah.com/licenses) before using or redistributing its font files.
- The repository includes a copy of the [Apache License 2.0 text](public/licenses/Apache-2.0.txt); the [official license text](https://www.apache.org/licenses/LICENSE-2.0) is also available.
- The bundled Apache text is not a repository-wide license. There is currently no root-level <code>LICENSE</code> file defining a single license for the project source and all assets.
