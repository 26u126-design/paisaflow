# PaisaFlow

Offline-first, privacy-first Android expense tracker built with **Flutter + native Kotlin**. Adapts the best operations and GUI patterns from top open-source GitHub expense trackers and popular Play Store apps, with on-device **GPay/UPI notification capture** and ultra-fast **Cash expense logging**.

## Features
- **Interactive Radial Donut & 1-Tap Category Ring** *(Monefy-inspired)*: Tap any category icon around the donut to jump straight into the calculator pad.
- **Horizontal Account Pills & Today-Paced Budget Bar** *(Cashew & Buckwheat-inspired)*: Live *"₹X/day safe to spend"* pacing with a `"Today"` marker pin.
- **Nature of Spending & 28-Day Heatmap** *(BudgetBakers & BeeCount-inspired)*: Grouped **Must / Need / Want** bar chart (`fl_chart`), category breakdown bars, and a 28-day spending heatmap.
- **Amount-First Calculator Keypad** *(Ivy Wallet-inspired)*: Live math evaluation (`120+45*2`), `+₹20/+₹50/+₹100/+₹500` quick pills, and instant Cash / UPI / Credit wallet switching.
- **On-Device GPay / UPI Auto-Capture** *(Play-Store-safe)*: Native Kotlin `NotificationListenerService` for GPay, PhonePe, Paytm, BHIM, HDFC, ICICI, and SBI — zero `READ_SMS` permission and zero cloud uploads.
- **Deduplication & Smart ATM Transfer**: SHA-256 120s-window deduplication prevents double-counting across GPay + bank alerts; ATM withdrawals are flagged for 1-tap **`Bank → Cash` transfer** conversion.
- **Quick Settings "+ Cash" Tile**: Native Android `TileService` launches straight into the Cash Calculator Pad.
- **Built-in Alert Simulators & CSV Export**: Test GPay/ATM parsing directly in the Review tab and export transactions to CSV.

## Tech Stack
- **UI & State**: Flutter (`ChangeNotifier` + `ListenableBuilder`), `fl_chart`, `intl`
- **Local Storage**: `sqflite` (SQLite), `shared_preferences`
- **Crypto**: `crypto` (SHA-256 dedup hashing)
- **Android Native Bridge**: Kotlin `MethodChannel`, `NotificationListenerService`, `TileService`

## Build & Run
```bash
flutter pub get
flutter test
flutter build apk --debug
```

On Android, open **Settings → Open Android Settings** inside PaisaFlow to enable **PaisaFlow UPI Capture** Notification Access.
