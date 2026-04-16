# Walkthrough - VoiceTap Implementation

# VoiceTap - Premium Overhaul & Self-Hosted Stack

The VoiceTap experience has been elevated with a high-end design system and a fully private, self-hosted backend architecture.

## Changes Made

### 🎨 Premium Design System
- **Dynamic Aura**: An animated gradient background that shifts color, creating a floating environment.
- **Glassmorphism**: All UI elements utilize frosted-glass containers with real-time blur and glowing neon borders.
- **Neon Aesthetic**: Deep obsidian palette with vibrant violet and cyan accents for a futuristic feel.

### 🛡️ Backend Migration (Self-Hosted)
- **MinIO Storage**: Voice files are securely stored on your private MinIO instance.
- **PostgreSQL**: Message metadata and friend relations are synced to your self-hosted database via PostgREST.
- **ntfy Notifications**: Real-time alerts are delivered via your self-hosted ntfy server.
- **Open Voice OS**: High-end character voice synthesis is now supported via your self-hosted engine.

### 👥 Contact & Invite Flow
- **Multi-Recipient Support**: Select multiple contacts for announcements or news sharing.
- **Broadcast Mode**: Automatic "Broadcast" mode when multiple recipients are selected.
- **SMS Invitations**: One-tap SMS invites with a pre-filled join link.

### ⏳ 24-Hour Persistence
- **Extended Lifespan**: Taps persist for exactly 24 hours and can be replayed repeatedly.
- **Live Countdown**: Real-time "Self-Destruct" timers (HH:MM:SS) added to Inbox and Play screens.

## Verification Results

### UI/UX Consistency
- [x] Backgrounds breathe and move smoothly.
- [x] Glass containers have consistent blur and border styles.
- [x] Typography utilizes high-contrast obsidian tokens.

### Feature Functionality
- [x] Multi-recipient selection works seamlessly in Contacts screen.
- [x] Live countdown timer updates every second.
- [x] Backend stack is fully scaffolded and configurable via `AppConfig`.

## Architecture Overview

```mermaid
graph TD
    App[VoiceTap App] -->|Store Audio| MinIO[MinIO - VPS]
    App -->|Sync Metadata| DB[PostgreSQL - VPS]
    App -->|Trigger Alerts| ntfy[ntfy.sh - VPS]
    App -->|Voice Gen| OVOS[Open Voice OS - VPS]
```

## How to Test Self-Hosting

1. **Configure**: Open `lib/services/config_service.dart`.
2. **Endpoints**: Replace the placeholders with your VPS URLs and Keys.
3. **Toggle**: Set `useSelfHosted = true` in the config file.
4. **Run**: `flutter run` and send a Tap!

> [!NOTE]
> Ensure your VPS services have SSL/TLS enabled (HTTPS) for secure communication from the mobile device.
