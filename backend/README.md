# VoiceTap Backend

## Architecture Overview

```
┌─────────────────┐     ┌─────────────────┐     ┌─────────────────┐
│   Flutter App   │────▶│   FastAPI       │────▶│   PostgreSQL    │
│                 │     │   Backend       │     │   Database      │
└─────────────────┘     └─────────────────┘     └─────────────────┘
                               │
                               ▼
                        ┌─────────────────┐
                        │   Novu          │
                        │   Notifications │
                        └─────────────────┘
                               │
                               ▼
                        ┌─────────────────┐
                        │   S3/MinIO      │
                        │   Audio Storage │
                        └─────────────────┘
```

## Tech Stack

- **API**: FastAPI (Python)
- **Database**: PostgreSQL
- **Auth**: Phone OTP via Twilio/Vonage
- **Notifications**: Novu
- **Storage**: S3/MinIO for audio files
- **Hosting**: Railway/Render/VPS

## Database Schema

### Users
- id (UUID)
- phone_number (unique)
- name
- created_at
- last_active
- is_premium
- premium_expires_at

### Taps (Voice Messages)
- id (UUID)
- sender_id (FK users)
- recipient_id (FK users)
- text
- audio_url
- created_at
- expires_at
- is_read
- is_deleted

### Friends
- id (UUID)
- user_id (FK users)
- friend_id (FK users)
- created_at
- status (pending/accepted/blocked)

### Subscriptions
- id (UUID)
- user_id (FK users)
- plan (free/premium)
- started_at
- expires_at
- payment_provider
- payment_id

## Monetization Strategy (Free for Users)

### Option 1: Freemium Model
- **Free Tier**: 5 taps/day, 24h expiry, standard voices
- **Premium ($4.99/mo)**: Unlimited taps, custom expiry, voice cloning, no ads

### Option 2: Ad-Supported
- Show interstitial ads after every 3rd tap playback
- Premium removes ads

### Option 3: B2B/Enterprise
- White-label for businesses
- Team communication tool
- Charge businesses, free for consumers

### Option 4: Tip/Gift Model
- Users can "tip" creators
- Take 15% platform fee

## API Endpoints

```
POST   /auth/send-otp          # Send OTP to phone
POST   /auth/verify-otp        # Verify OTP, return JWT
POST   /auth/refresh           # Refresh JWT token

GET    /users/me               # Get current user
PATCH  /users/me               # Update profile
DELETE /users/me               # Delete account

GET    /taps                   # Get received taps
POST   /taps                   # Send a tap
GET    /taps/{id}              # Get tap details
DELETE /taps/{id}              # Delete tap
POST   /taps/{id}/read         # Mark as read

GET    /friends                # List friends
POST   /friends                # Add friend
DELETE /friends/{id}           # Remove friend
POST   /friends/{id}/block     # Block user

GET    /subscription           # Get subscription status
POST   /subscription/checkout  # Create checkout session
POST   /subscription/webhook   # Handle payment webhook
```

## Setup Instructions

1. Install dependencies:
```bash
pip install -r requirements.txt
```

2. Set environment variables:
```bash
cp .env.example .env
# Edit .env with your credentials
```

3. Run migrations:
```bash
alembic upgrade head
```

4. Start server:
```bash
uvicorn main:app --reload
```
