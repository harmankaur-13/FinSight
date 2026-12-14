# FinSight

> **Personal & Business Financial Intelligence Platform**

**Live Demo:** [https://finsight-umber-rho.vercel.app/](https://finsight-umber-rho.vercel.app/)

FinSight is a financial intelligence and portfolio analytics web application built with React and Vite. It helps users track holdings, simulate long-term compounding, monitor portfolio drift, and explore live market quotes and financial news through persona-tailored dashboards—with full light/dark theme support and local-first persistence.

---

## Key Features

### 1. Multi-Persona Dashboards
FinSight adapts its metrics, charts, and workflows to three distinct user personas:
- **Student (`/student-dashboard`)**: Monthly savings tracking, emergency fund milestones, custom financial goals, educational modules, future value compound simulations, and contextual assistant tips.
- **Business (`/business-dashboard`)**: Working capital health, operating runway metrics, active equity/debt holdings, risk concentration, multi-year projections, and portfolio asset management.
- **Tech / Enterprise (`/tech-dashboard`)**: Enterprise technology spend and budget utilization breakdown, sector exposure, target allocation drift monitoring, and executive rebalancing recommendations.
- **One-Click Demo Switcher**: Instant switching between Student, Business, and Tech personas from the navigation bar without re-authenticating.

### 2. Portfolio Management & Rebalancing Engine
- **Full Holdings CRUD**: Add, edit, and delete investments across five asset classes (Equities, Mutual Funds, Fixed Income, Crypto, and Cash).
- **Live Calculations**: Automatic recalculation of total valuation, invested capital, net profit/loss, and asset allocation percentages.
- **Automated Rebalance Engine**: Computes allocation drift against target percentages and recommends buy/sell adjustments.

### 3. Interactive Visualizations & Simulations
- **Portfolio Performance Chart**: Recharts time-series visualization tracking historical portfolio value.
- **Asset Allocation Donut**: Interactive SVG donut chart with hover highlights and percentage breakdowns.
- **Future Value Compound Calculator**: Configurable monthly contributions, time horizons (1–30 years), and expected annual return rates.

### 4. Live Stock Ratings & Market News
- **Equity Intelligence (`/ratings`, `/stocks`, `/markets`)**: Tracks 12 curated equities (`RELIANCE`, `TCS`, `INFY`, `HDFCBANK`, `ICICIBANK`, `TATAMOTORS`, `BHARTIARTL`, `ITC`, `SBIN`, `LT`, `HINDUNILVR`, `M&M`) with live Finnhub quotes, offline fallback data, sector filtering, sorting, and keyword search.
- **Financial News Feed (`/news`)**: Live Finnhub market news with resilient curated fallbacks, category filtering (Markets, Technology, Economy, Global, Crypto), sentiment tags, and source links.

### 5. Auth, Onboarding & User Settings
- **Authentication & Demo Access (`/login`, `/signup`)**: Account signup, login, and instant demo guest access.
- **Guided Onboarding (`/onboarding`)**: Multi-step wizard that collects persona selection, financial profile inputs, initial holdings, and goals.
- **Floating Settings & Theme Support (`/settings`)**: Light/Dark mode powered by React `ThemeContext` and CSS custom properties, avatar/profile customization, and persona-isolated financial preferences.

### 6. Standalone Hardened MySQL Database (`database/`)
- **11 Core Tables + Migration Ledger**: Covers users, profiles, financial accounts, portfolio holdings, transactions, financial goals, target allocations, value history, business details, technology expenditure, user preferences, and `schema_migrations`.
- **Immutable Ledger & Integrity Enforcement**: `BEFORE UPDATE` / `BEFORE DELETE` triggers prevent transaction tampering, composite foreign keys enforce account/tenant isolation, and 72 automated integrity tests validate the schema.
- **Decoupled Design**: Operates as an independent backend-ready SQL layer without coupling to the local-first React frontend.

---

## Application Routes

| Route | Access | Description |
| :--- | :--- | :--- |
| `/` | Public | Landing page (redirects to active dashboard when authenticated) |
| `/features`, `/about` | Public / Authenticated | Platform overview and feature showcase |
| `/ratings`, `/stocks`, `/markets` | Public / Authenticated | Equity ratings, live quotes, and sector filtering |
| `/news` | Public / Authenticated | Market news feed with category and sentiment filters |
| `/login`, `/signup` | Public | Authentication and one-click demo access |
| `/onboarding` | Protected | Multi-step persona and portfolio setup wizard |
| `/dashboard` | Protected | Redirects to the user's active persona dashboard |
| `/student-dashboard` | Protected (`student`) | Student financial dashboard |
| `/business-dashboard` | Protected (`business`) | Business treasury and runway dashboard |
| `/tech-dashboard` | Protected (`tech`) | Tech enterprise spend and allocation dashboard |
| `/settings` | Protected | Profile, financial preferences, and theme settings |

---

## Tech Stack

| Category | Technologies |
| :--- | :--- |
| **Frontend** | React 18.3.1, React Router DOM 6.26.2 |
| **Build Tool** | Vite 5.4.3 |
| **Charts** | Recharts 3.10.1 & Custom SVG Visualizations |
| **Styling** | Vanilla CSS3 (Custom Properties, Light/Dark Themes) |
| **Persistence** | Browser `localStorage` (`useFinanceData`, `ThemeContext`) |
| **Market Data** | Finnhub Stock Quote & Market News APIs with offline fallbacks |
| **Database** | MySQL 8.0+ / 9.7.1+ (InnoDB, `utf8mb4_unicode_ci`, Triggers & Migrations) |
| **Testing** | Vitest 2.1.9 + MySQL Integrity Test Suite |
| **Hosting** | Vercel |

---

## Getting Started

### Prerequisites
- **Node.js** (v18+ recommended) and **npm**
- *(Optional)* A **Finnhub API key** for live stock quotes and news (the app falls back gracefully to curated sample data if omitted)
- *(Optional)* **MySQL 8.0+** if you want to provision the standalone `finsight_db` schema

### Installation & Local Development

```bash
# 1. Clone the repository
git clone <your-repo-url>
cd FinSight

# 2. Install dependencies
npm install

# 3. Configure environment variables (optional)
cp .env.example .env
# Add your Finnhub key to .env:
# VITE_FINNHUB_API_KEY=your_api_key_here

# 4. Start the development server (http://localhost:5173)
npm run dev
```

### Available Scripts

| Command | Description |
| :--- | :--- |
| `npm run dev` | Start the Vite development server on port `5173` |
| `npm run build` | Build the production bundle into `dist/` |
| `npm run preview` | Preview the production build locally |
| `npm test` | Run the Vitest unit and integration test suite |

---

## Environment Variables

Defined in [.env.example](.env.example):

| Variable | Required | Description |
| :--- | :--- | :--- |
| `VITE_FINNHUB_API_KEY` | Optional | Finnhub API key for live equity quotes and market news. When unset or offline, FinSight automatically uses built-in fallback data. |

---

## Deployment

The frontend is a static Vite SPA deployed on **Vercel**:
- **Live URL:** [https://finsight-umber-rho.vercel.app/](https://finsight-umber-rho.vercel.app/)
- **Build Command:** `npm run build`
- **Output Directory:** `dist`

---

## Project Structure

```text
FinSight/
├── database/                   # Standalone hardened MySQL database architecture
│   ├── migrations/             # Sequential versioned migrations (001, 002)
│   ├── tests/                  # Automated MySQL integrity test runner
│   ├── README.md               # Database architecture and operational runbook
│   ├── schema.sql              # Complete DDL schema definition
│   ├── seed.sql                # Atomic demonstration seed data
│   ├── test_reset.sql          # Safe-by-default test database reset script
│   └── verify.sql              # Catalog audit and persona verification queries
├── public/                     # Static assets, favicons, and images
├── src/
│   ├── components/             # Reusable UI components, modals, and charts
│   ├── context/                # Global ThemeContext (Light/Dark mode)
│   ├── data/                   # Mock datasets and curated equity data
│   ├── hooks/                  # Custom hooks (useFinanceData)
│   ├── layouts/                # Layout wrappers (AdaptiveLayout, DashboardLayout, PublicLayout)
│   ├── pages/                  # Route views and persona dashboards
│   ├── services/               # Finnhub quotes, news APIs, and sentiment analysis
│   ├── tests/                  # Integration and data-flow test suites
│   ├── utils/                  # Financial calculations and value history utilities
│   ├── App.jsx                 # Top-level router and route guards
│   ├── index.css               # Design tokens, themes, and global styles
│   └── main.jsx                # React root entry point
├── .env.example                # Environment variable template
├── index.html                  # HTML entry point
├── package.json                # Dependencies and npm scripts
└── vite.config.js              # Vite and Vitest configuration
```

---

## Database Documentation

For full schema details, migration instructions, and integrity verification steps, see [database/README.md](database/README.md).
