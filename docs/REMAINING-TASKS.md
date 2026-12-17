# Remaining Tasks — OpenCode Automation

Last updated: 2026-12-16

این سند تنها چک‌لیست فعال پروژه است. موارد تکمیل‌شده و مواردی که کاربر به‌عنوان محدودیت پذیرفته است، از فهرست کارهای باقی‌مانده حذف شده‌اند. هیچ تست، بررسی یا دامنه جدیدی به پروژه اضافه نمی‌شود.

## New task — activate the OpenCode security preflight

- [ ] Update the test clone from the security-enabled `mini` branch and confirm its working tree is clean before pulling.
- [ ] Run `tests/Test-OpenCodeSecurity-Policy.ps1` and `tests/Test-Runner-Isolated.ps1` from a main-branch checkout (the minimal mini branch intentionally does not carry the test suite).
- [ ] Run `local-agent/Test-OpenCodeSecurity.ps1` against the pinned OpenCode 2.5.1 CLI from the updated mini clone. It checks the effective project permissions and saved approvals using read-only diagnostics; no model or issue/comment write occurs.
- [ ] Require `SECURITY_PREFLIGHT=PASS`. If the guard fails, preserve the output and keep Runner at **NO-GO**; do not bypass or weaken the guard.
- [ ] Keep shell-bypass resistance and provider-internal model fallback recorded as **NOT VERIFIED**. The new policy is not an OS sandbox.

**Status:** `SOURCE IMPLEMENTED — LOCAL PREFLIGHT PENDING`.

## تنها مورد باقی‌مانده — نیازمند کامپیوتر فیزیکی جداگانه

- [ ] **تأیید بازتولیدپذیری مستقل:** روی یک کامپیوتر فیزیکی دیگر، از مخزن یک clone تازه تهیه و بازتولیدپذیری مستقل را بررسی کن.
- [ ] در کامپیوتر دوم هیچ credential، وضعیت اختصاصی دستگاه، فایل‌های runtime از جمله State/Logs، نسخه پشتیبان یا داده وابسته به کامپیوتر فعلی منتقل نشود.
- [ ] clone یا پوشه دوم روی همین کامپیوتر، جایگزین این تأیید مستقل نیست.

**وضعیت:** `DEFERRED — NOT VERIFIED`؛ در حال حاضر کامپیوتر فیزیکی دوم در دسترس نیست.

## موارد بسته‌شده و خارج از این چک‌لیست

- Group 1 — Security and release closure: بسته‌شده؛ دو محدودیت امنیتی/مدل با وضعیت `NOT VERIFIED` صریحاً برای sign-off پذیرفته شده‌اند و PASS محسوب نمی‌شوند.
- Group 2 — VS Code task/runtime: بسته‌شده با `SCOPED PASS`؛ اجرای task ورودی Watcher و راه‌اندازی مجدد/فعال‌سازی مجدد Extension Host مشاهده شد.
- سایر مراحل پذیرش و پیاده‌سازی ثبت‌شده در سند وضعیت پیاده‌سازی تکمیل شده‌اند.

تا زمانی که Group 3 تکمیل یا صریحاً به‌عنوان محدودیت نهایی پذیرفته نشده است، وضعیت نهایی پروژه `BLOCKED` باقی می‌ماند.

## Scope clarification — 2026-12-16

The Master Test Suite's latest report is **24 PASS, 0 FAIL, 7 NOT VERIFIED**. Those seven labels describe the automated suite's coverage; they do not create seven new active tasks or supersede the project's recorded scoped acceptance decisions. In particular, the manual VS Code checks remain **SCOPED PASS**, the previously accepted Group 1 limitations remain accepted as **NOT VERIFIED** (not PASS), and synthetic Runner redaction evidence is limited to its documented synthetic scope. The detailed evidence and item-by-item interpretation are recorded in [LOCAL-AGENT-IMPLEMENTATION-STATUS.md](LOCAL-AGENT-IMPLEMENTATION-STATUS.md).

The active remaining tasks are the local no-model security-preflight activation above and the separate-physical-computer clean-clone reproducibility check described below. No model call, GitHub publication, additional runtime probe, or new acceptance category was performed or authorized by these local tests.
