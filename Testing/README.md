# QuantaChain Mobile Testing Suite (Chapter 5)

Organized into the four Chapter 5 testing categories, each containing a dedicated `30_percent/` subfolder for the 4 implemented 30% modules (**Authentication & Access Control**, **Multi-Source Data Aggregation**, **Admin Dashboard & System Monitoring**, and **Trading & Order Execution**) alongside full-application tests.

## Folder Structure
- `unit test/` — `30_percent/` + `full_app_unit_test.dart`
- `functional test/` — `30_percent/` + `full_app_functional_test.dart`
- `integration test/` — `30_percent/` + `full_app_integration_test.dart`
- `automated testing/` — `30_percent/` + `full_app_automated_suite_test.dart`
- `run_tests.ps1` — Clean, color-coded PowerShell test runner for screenshots

## Clean Screenshot-Ready Run Commands (`run_tests.ps1`)
```powershell
cd d:\University\fyp\development\quantachain

.\Testing\run_tests.ps1 unit         # Figure 5.1: Unit Testing (30%)
.\Testing\run_tests.ps1 functional   # Figure 5.2: Functional Testing (30%)
.\Testing\run_tests.ps1 rules        # Figure 5.3: Business Rules Testing (30%)
.\Testing\run_tests.ps1 integration  # Figure 5.4: Integration Testing (30%)
.\Testing\run_tests.ps1 30           # Figure 5.5: All 30% Implementation Suites
.\Testing\run_tests.ps1 all          # Figure 5.6: Complete Chapter 5 Suite
.\Testing\run_tests.ps1 automated    # Automated Testing (30%) only
```
