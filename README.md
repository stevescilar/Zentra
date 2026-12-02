# Zentra

An offline-first personal finance, budgeting, loan/bill tracking, and SMS auto-tracking app built with Flutter.

Zentra is tailored for **KES / M-Pesa & Kenyan bank SMS workflows** while supporting configurable currencies, local SQLite persistence, interactive cashflow analytics, and formatted PDF report exports.

---

## Key Features

- **Dashboard & Net Worth**
  - Consolidated net worth across wallets (`M-Pesa`, `Cash`, `Bank`, `Savings`)
  - Monthly income, expense, and net cashflow summary
  - One-tap **Hide Balances** privacy toggle and quick transaction entry
- **Transactions Ledger**
  - Expense, income (with minor-income tagging), and wallet-to-wallet transfers with optional fee tracking
  - Search and filter by type, wallet, category, or SMS-captured records
- **On-Device SMS Auto-Tracker (Android)**
  - Parses incoming M-Pesa, bank, and utility SMS alerts (`Ksh` / `Shs` / Paybill / Till / reference codes) via `SmsParserService`
  - Filters out OTPs, promotional messages, and failed transactions
  - Deduplicates ingested alerts by transaction reference code
  - **Adaptive Rule Learning:** Approving or categorizing a reviewed SMS learns a merchant/sender rule (`sms_rules`) to auto-allocate similar alerts next time
- **Planning (Budgets, Bills, Loans, Goals & Wallets)**
  - **Monthly Budgets:** Category or overall spending limits with live progress tracking
  - **Recurring Bills:** Due reminders with one-tap mark-as-paid (records expense & advances due date)
  - **Loan Bills:** Track lender, principal, installment amount, next due date, and remaining balance with installment payment recording
  - **Savings Goals & Wallets:** Contribute toward targets and manage multi-wallet balances
- **Analytics**
  - Interactive Daily, Monthly, and Yearly income vs. expense charts powered by `fl_chart`
  - Category expense breakdown with transaction drill-down
- **PDF Report Export**
  - Generates formatted multi-page A4 PDF reports saved under `zentra_exports/` and shareable via the OS share sheet:
    - Filtered Transactions Ledger PDF
    - Analytics Summary & Period Transactions PDF
    - Budgets, Bills & Loans Planning PDF

---

## Architecture & Project Structure

Zentra follows a layered **MVVM + Repository** structure with local SQLite (`sqflite` / `sqflite_common_ffi`) persistence:

```text
lib/
├── main.dart                         # App bootstrap & FinanceRepository initialization
├── app/
│   └── zentra_app.dart               # Root MaterialApp, themes & service wiring
├── data/
│   ├── repositories/
│   │   └── finance_repository.dart   # Single source of truth & state synchronization
│   └── services/
│       ├── database_service.dart     # Local SQLite schema (v3) & CRUD queries
│       ├── pdf_export_service.dart   # A4 PDF generation, storage & sharing
│       ├── sms_parser_service.dart   # M-Pesa / bank SMS regex parser & rule matcher
│       └── sms_platform_service.dart # Android MethodChannel/EventChannel bridge
├── domain/
│   ├── id_generator.dart
│   └── models/                       # Immutable domain models (wallets, transactions, loans, etc.)
└── ui/
    ├── core/                         # Theme, formatters, reusable cards, PDF export dialog
    └── features/                     # Feature views & ChangeNotifier ViewModels
        ├── analytics/
        ├── budgets_bills/
        ├── home/
        ├── sms_center/
        └── transactions/

android/                              # Android host project, launcher assets & MainActivity SMS bridge
test/                                 # Unit & widget tests (repository, SMS parser, PDF export, UI)
```

---

## Tech Stack

- **Framework:** Flutter (`Dart SDK ^3.13.5`)
- **Local Storage:** `sqflite`, `sqflite_common_ffi`, `path_provider`, `path`
- **Charts & Formatting:** `fl_chart`, `intl`
- **PDF & Sharing:** `pdf`, `share_plus`
- **Linting:** `flutter_lints`

---

## Getting Started

### Prerequisites

- Flutter SDK (with Dart `^3.13.5`)
- Android Studio / Android SDK (for Android builds) or Windows desktop toolchain

### Setup & Run

```bash
# 1. Install dependencies
flutter pub get

# 2. Run on a connected device or emulator
flutter run
```

### Verification & Builds

```bash
# Static analysis
flutter analyze

# Unit and widget tests
flutter test

# Build Android debug APK
flutter build apk --debug
```

---

## Android SMS Permissions

Live SMS inbox scanning and real-time listener events on Android require `READ_SMS` and `RECEIVE_SMS` declared in `android/app/src/main/AndroidManifest.xml` and handled natively in `MainActivity.kt`.

> **Note on Google Play distribution:** `READ_SMS` and `RECEIVE_SMS` are restricted permissions on Google Play. Direct/sideloaded APK builds can use live SMS ingestion directly, while a Play Store release should pair or replace SMS permissions with Android `NotificationListenerService` or statement import flows.
