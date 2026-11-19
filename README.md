# FinSight

> Personal & Business Financial Intelligence Platform

FinSight is a modern financial intelligence and portfolio analytics web platform designed to help users track, manage, simulate, and optimize their investments through persona-tailored dashboards.

It brings multi-asset portfolio tracking, live market quotes, illustrative research ratings, real-time financial news, portfolio rebalancing, future value simulations, and personalized financial preferences together into a unified, responsive interface with native light and dark modes.

---

## Key Features

### 1. Tailored Multi-Persona Dashboards
FinSight dynamically adapts its dashboard interface, metrics, and workflows to three distinct personas:
- **Student Learner (`/student-dashboard`)**: Monthly savings tracking, emergency fund milestones, custom financial goals, interactive financial education modules, video explainers, future value compound simulations, and contextual assistant suggestions.
- **Business Intelligence (`/business-dashboard`)**: Working capital health, revenue and operating runway metrics, active equity/debt holdings, market risk concentration, multi-year financial projections, and portfolio asset management.
- **Tech / Enterprise (`/tech-dashboard`)**: Large enterprise sector exposure, cost/loss risk metrics, strategic acquisition simulation (e.g. Crunch acquisition scenario), target allocation drift monitoring, and executive rebalancing recommendations.
- **One-Click Demo Switcher**: Instant switching between Student, Business, and Big Tech personas from the navigation bar without re-authenticating.

### 2. User Profile & Floating Settings
- **Discreet Floating Settings Panel**: Accessible via a persistent top-navigation gear trigger and profile avatar on all authenticated pages.
- **Personal Information**: Customizable avatar with presets or custom image URLs, human-friendly name parsing (`formatHumanName`), email management, and active persona switching.
- **Persona-Specific Financial Preferences**: Isolated financial preference fields tailored to each persona (Student budget & savings goals, Business working capital & runway thresholds, Tech enterprise capital budgets & allocation targets).
- **Appearance & Theme**: Seamless Light and Dark mode switching powered by React `ThemeContext` and CSS variables, synchronized with system preferences and persistent in `localStorage`.
- **Security & Privacy Safeguards**: Local-first architecture disclosure, secure sign-out, and protected reset safeguards.

### 3. Live Stock Ratings & Equity Intelligence (`/ratings`)
- **12 Curated Equities**: Comprehensive tracking across major Indian and global market sectors:
  - Reliance Industries (`RELIANCE`), Tata Consultancy Services (`TCS`), Infosys (`INFY`), HDFC Bank (`HDFCBANK`), ICICI Bank (`ICICIBANK`), Tata Motors (`TATAMOTORS`), Bharti Airtel (`BHARTIARTL`), ITC Limited (`ITC`), State Bank of India (`SBIN`), Larsen & Toubro (`LT`), Hindustan Unilever (`HINDUNILVR`), and Mahindra & Mahindra (`M&M`).
- **Live Finnhub Quotes & Graceful Fallback**: Fetches live market prices with seamless offline fallback to curated sample data and clear status badges.
- **Comprehensive Research Analytics**: Illustrative buy/hold/sell consensus gauges, target price spreads, P/E ratios, risk indicators, and market sentiment metrics.
- **Dynamic Filtering & Search**: Real-time filtering by sector (Tech, Banking, Auto, FMCG, Conglomerate, Infrastructure), sorting by price, rating, or market cap, and live keyword search.

### 4. Real-Time Financial News (`/news`)
- **Live Market News Feed**: Integrates with the Finnhub Market News API with resilient fallback to curated market intelligence.
- **Category Filtering**: Explore news across Markets, Technology, Economy, Global, and Cryptocurrency.
- **Rich Article Cards**: Sentiment analysis tags, relative publication timestamps, source attribution, and external article reading links.

### 5. Portfolio Management & Interactive Rebalance Engine
- **Full Investment CRUD**: Add, edit, and delete holdings across five asset classes: Equities, Mutual Funds, Fixed Income, Crypto, and Cash.
- **Real-Time Financial Calculations**: Instant recalculation of total portfolio valuation, invested capital, net profit/loss, and asset allocation percentages.
- **Automated Rebalancing Engine**: Calculates portfolio drift against target allocations and generates recommended buy/sell rebalancing trades with exact currency amounts.

### 6. Interactive Visualizations & Simulations
- **Portfolio Performance Chart**: Interactive Recharts time-series line chart tracking historical portfolio value and growth trajectories.
- **Interactive Asset Allocation Donut**: Custom SVG donut chart featuring animated hover highlights, percentage breakdowns, and legend indicators.
- **Future Value Compound Calculator**: Interactive compounding simulation with configurable monthly contributions, investment time horizons (1–30 years), and expected annual returns.

### 7. Authentication, Onboarding & Routing
- **Complete Auth System**: Sign up, login, demo guest access, and profile switching.
- **Guided Onboarding Wizard (`/onboarding`)**: Collects investment experience, risk tolerance, and starting balances to bootstrap a tailored portfolio.
- **Route Protection**: Role-based `ProtectedRoute` guards and `AdaptiveLayout` ensuring public visitors and authenticated members receive appropriate navigation and access.

---

### 8. Hardened Relational Database (Standalone MySQL Engine)
- **11 Core Tables + Migration Ledger**: Full relational data model covering Users, Profiles, Financial Accounts, Portfolio Holdings, Transactions, Financial Goals, Target Allocations, Portfolio Value History, Business Financial Details, Technology Expenditure, User Preferences, and `schema_migrations`.
- **Append-Only Immutable Ledger**: Hardware/trigger-enforced ledger protection with `BEFORE UPDATE` and `BEFORE DELETE` triggers rejecting transaction tampering.
- **Reversal Validation Engine**: Mathematical mirror validation ensuring reversals negate net cash impacts (`net_amount = -orig.net_amount`) with zero-impact verification and anti-chaining guards.
- **Composite Ownership Integrity**: Multi-column composite foreign keys (`user_id, account_id`, `user_id, account_id, holding_id`, `user_id, reversal_id`) guaranteeing complete tenant and account data segregation at the storage engine level.
- **Referential Action Duality**: 7 core ledger foreign keys enforcing `ON UPDATE RESTRICT ON DELETE RESTRICT` (preventing indirect trigger bypass) balanced with 7 peripheral user foreign keys using `ON UPDATE CASCADE ON DELETE CASCADE`.
- **Permanent Installation (`finsight_db`)**: Permanently installed and verified on MySQL Community Server 9.7.1 (port 3306) with 72 automated integrity tests passing.
- **Decoupled Architecture**: MySQL operates as an independent backend-ready data store without direct coupling to the current React frontend.

---

## Tech Stack

| Category | Technologies |
| :--- | :--- |
| **Frontend Framework** | React 18.3.1 (Functional Components, Hooks, Context, Memoization) |
| **Build Tool & Dev Server** | Vite 5.4.3 (ESM, Fast HMR, Rollup Bundler) |
| **Routing** | React Router DOM v6.26.2 (Nested Routes, Protected Route Guards, Adaptive Layouts) |
| **Charts & Visualizations** | Recharts 3.10.1 & Custom SVG Visualizations |
| **Styling & Design System** | Vanilla CSS3 (Custom Properties / Design Tokens, Light/Dark Modes, Glassmorphism, Micro-animations) |
| **Frontend Persistence** | Local-First Architecture via Browser LocalStorage (`useFinanceData`, `ThemeContext`) |
| **Relational Database** | MySQL Community Server 9.7.1 (`finsight_db`, InnoDB, `utf8mb4_unicode_ci`, Immutable Ledger Triggers) |
| **APIs & Data Services** | Finnhub Stock Quote & Market News APIs, TejHQ Daily OHLCV NSE Quotes with offline circuit fallbacks |
| **Testing** | Vitest 2.1.9 (**258 tests across 17 test suites**, 100% passing) + Playwright E2E + 72 Automated MySQL Integrity Tests |

---

## Project Structure

```text
FinSight/
├── database/               # Standalone hardened MySQL database architecture
│   ├── migrations/         # Sequential versioned migrations (001_initial_schema, 002_integrity_hardening)
│   ├── tests/              # 72-test automated integrity runner on isolated disposable MySQL instances
│   ├── README.md           # Comprehensive database architecture and operational runbook
│   ├── schema.sql          # Complete DDL schema definition for fresh installations
│   ├── seed.sql            # Atomic, safe, non-destructive dynamic demonstration seed data
│   ├── test_reset.sql      # Safe-by-default test reset script (requires explicit confirmation)
│   └── verify.sql          # 10-section automated catalog audit and persona verification suite
├── docs/                   # Centralized engineering and architectural documentation hub
│   ├── README.md           # Documentation index and navigation map
│   ├── summary.md          # Comprehensive executive and functional summary
│   ├── decision.md         # Chronological Architecture Decision Records (ADR) and change log
│   ├── system.md           # Technical system design, component hierarchy, and data models
│   └── flow.md             # Code execution, bootstrapping lifecycles, and data mutation pipelines
├── e2e/                    # Playwright end-to-end multi-persona test scenarios
├── public/                 # Static assets, favicons, and media
├── src/
│   ├── components/         # Reusable UI components, modals, and charts
│   ├── context/            # Global ThemeContext (Light/Dark mode)
│   ├── data/               # Mock data and stock datasets
│   ├── hooks/              # Custom hooks (useFinanceData)
│   ├── layouts/            # Layout wrappers (AdaptiveLayout, DashboardLayout, PublicLayout)
│   ├── pages/              # Application route views and dashboards
│   ├── services/           # Market quotes and news API services
│   ├── tests/              # Frontend unit, integration, and journey test suites
│   ├── utils/              # Pure financial calculation logic and utilities
│   ├── App.jsx             # Router and top-level route configuration
│   ├── index.css           # Global design system, theme tokens, and typography
│   └── main.jsx            # React root entry point
├── index.html              # HTML entry point
├── package.json            # Project dependencies and scripts
├── playwright.config.js    # Playwright configuration
└── vite.config.js          # Vite configuration
```

---

## Documentation Hub

Explore the exhaustive engineering specifications inside [docs/](file:///Users/harman/Documents/FinSight/docs/):
- **[docs/summary.md](file:///Users/harman/Documents/FinSight/docs/summary.md)**: Full platform mission, multi-persona specifications, and quality metrics.
- **[docs/decision.md](file:///Users/harman/Documents/FinSight/docs/decision.md)**: Complete chronological change log and Architectural Decision Records (ADR).
- **[docs/system.md](file:///Users/harman/Documents/FinSight/docs/system.md)**: System architecture, component trees, data models, and formula reference.
- **[docs/flow.md](file:///Users/harman/Documents/FinSight/docs/flow.md)**: Bootstrapping sequence, state mutation pipelines, and API integration flows.
- **[database/README.md](file:///Users/harman/Documents/FinSight/database/README.md)**: MySQL database architecture, schema migration ledger, and integrity verification runbook.
