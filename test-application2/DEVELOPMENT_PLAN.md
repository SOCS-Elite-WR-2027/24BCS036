# BreakdownBuddy — Development Plan

## Project Overview

BreakdownBuddy is a roadside assistance mobile application designed to help stranded drivers request:
- Nearby mechanic assistance
- Towing
- Emergency fuel delivery
- Flat-tyre assistance
- Dead-battery assistance

Planned capabilities include sharing driver location with an authorized provider, showing service information and ETA when supported, safe first-step troubleshooting guidance, and emergency contact storage.

## Roles

- **Driver:** profile, vehicles, assistance requests, request status, and emergency contacts.
- **Service provider:** profile, service coverage, availability, and assigned requests.
- **Administrator:** user/provider management, service categories, pricing rules, and operational oversight.

## Actual Baseline Stack (Observed in Phase 01)

This repository is currently a **Flutter project template** — no application code, backend, database, or test suite has been created yet.

- **Intended Mobile Framework:** Flutter `3.50.4` (channel `stable`, Dart `3.14.4`) targeting `test-application2/Source-Code/`
- **Backend / Database / ORM:** Not yet present or configured in the repository
- **Build Artifacts Folder:** `test-application2/apk/` (documentation only)
- **Screenshots / Assets Folder:** `test-application2/assets/screenshots/` (`.gitkeep` only)
- **Agent & Template Tooling:** `test-application2/setup/`, `test-application2/opencode.json`
- **Repository Root:** `mobile-application2/` (`origin`: `https://github.com/SOCS-Elite-WR-2027/24BCS036.git`, branch: `main`)

## Technology Rule

The existing repository is the source of truth. Do not replace working technology, assume an unconfigured stack, or overwrite existing template files and Git history.

## 25-Phase Execution Sequence

Each phase produces **one meaningful commit** and **one verified push** to `origin/main` after passing mandatory pre-commit checks.

| Phase | Title | Planned Commit Message |
| :--- | :--- | :--- |
| 01 | Repository audit and baseline | `feat(phase-01): audit and document project baseline` |
| 02 | Environment and dependency baseline | `feat(phase-02): verify environment and dependencies` |
| 03 | UI design system | `feat(phase-03): establish reusable UI design system` |
| 04 | Navigation and screen structure | `feat(phase-04): organize application navigation` |
| 05 | Splash and onboarding | `feat(phase-05): implement app launch and onboarding` |
| 06 | Authentication and session management | `feat(phase-06): implement secure authentication flow` |
| 07 | Driver profile and vehicles | `feat(phase-07): implement driver and vehicle profiles` |
| 08 | Driver dashboard | `feat(phase-08): build driver assistance dashboard` |
| 09 | GPS and map foundation | `feat(phase-09): implement location and map foundation` |
| 10 | Nearby provider discovery | `feat(phase-10): implement nearby provider discovery` |
| 11 | Service details and pricing | `feat(phase-11): add service details and pricing estimates` |
| 12 | Assistance booking | `feat(phase-12): implement roadside assistance booking` |
| 13 | Provider registration and profiles | `feat(phase-13): implement provider registration and profiles` |
| 14 | Provider availability and request management | `feat(phase-14): implement provider request management` |
| 15 | Tracking and ETA | `feat(phase-15): implement authorized tracking and ETA` |
| 16 | Emergency contacts | `feat(phase-16): add emergency contact management` |
| 17 | DIY troubleshooting guides | `feat(phase-17): add roadside troubleshooting guides` |
| 18 | Notifications | `feat(phase-18): implement assistance notifications` |
| 19 | Backend API integration | `feat(phase-19): strengthen backend API integration` |
| 20 | Database integrity and migrations | `feat(phase-20): improve database integrity and migrations` |
| 21 | Security and authorization audit | `feat(phase-21): harden application security and permissions` |
| 22 | Payment workflow (only if approved and configured) | `feat(phase-22): implement secure payment workflow` |
| 23 | Integrated testing and regression | `feat(phase-23): complete application regression testing` |
| 24 | Android release preparation | `feat(phase-24): prepare Android release build` |
| 25 | Final integration and handover | `feat(phase-25): finalize BreakdownBuddy project handover` |
