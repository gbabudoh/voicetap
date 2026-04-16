-- VoiceTap Self-Hosted Schema (PostgreSQL)

-- Profiles table for users and contact discovery
CREATE TABLE profiles (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    phone_number TEXT UNIQUE NOT NULL,
    is_app_user BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Taps table for message metadata
CREATE TABLE taps (
    id UUID PRIMARY KEY,
    sender_id TEXT REFERENCES profiles(id),
    sender_name TEXT NOT NULL,
    recipient_id TEXT REFERENCES profiles(id),
    text TEXT,
    audio_url TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    is_read BOOLEAN DEFAULT FALSE
);

-- Indexes for performance
CREATE INDEX idx_taps_recipient ON taps(recipient_id);
CREATE INDEX idx_taps_expires ON taps(expires_at);

-- Helper to find active taps for a recipient
-- SELECT * FROM taps WHERE recipient_id = 'user_abc' AND expires_at > NOW();
