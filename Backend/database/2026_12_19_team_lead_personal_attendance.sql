-- METS: Team Lead personal attendance
-- Run this only after taking a database backup and confirming the target database.
-- Safe for an existing database: creates a new table; does not alter employee attendance.

CREATE TABLE IF NOT EXISTS team_lead_attendance (
    id SERIAL PRIMARY KEY,
    team_lead_id INTEGER NOT NULL REFERENCES team_lead_profiles(id) ON DELETE CASCADE,
    attendance_date DATE NOT NULL,
    check_in TIMESTAMPTZ NULL,
    check_out TIMESTAMPTZ NULL,
    check_in_latitude DOUBLE PRECISION NULL,
    check_in_longitude DOUBLE PRECISION NULL,
    check_out_latitude DOUBLE PRECISION NULL,
    check_out_longitude DOUBLE PRECISION NULL,
    check_in_photo_url VARCHAR(500) NULL,
    check_out_photo_url VARCHAR(500) NULL,
    face_verified_at_check_in BOOLEAN NOT NULL DEFAULT FALSE,
    face_verified_at_check_out BOOLEAN NOT NULL DEFAULT FALSE,
    liveness_verified_at_check_in BOOLEAN NOT NULL DEFAULT FALSE,
    liveness_verified_at_check_out BOOLEAN NOT NULL DEFAULT FALSE,
    approval_status VARCHAR(20) NOT NULL DEFAULT 'pending',
    review_reason TEXT NULL,
    reviewed_by INTEGER NULL REFERENCES users(id),
    reviewed_at TIMESTAMPTZ NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_team_lead_attendance_date UNIQUE (team_lead_id, attendance_date)
);

CREATE INDEX IF NOT EXISTS ix_team_lead_attendance_team_lead_id
    ON team_lead_attendance(team_lead_id);
CREATE INDEX IF NOT EXISTS ix_team_lead_attendance_attendance_date
    ON team_lead_attendance(attendance_date);
