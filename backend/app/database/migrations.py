"""
Tiny, safe schema upgrades for PostgreSQL.

Base.metadata.create_all() creates NEW tables but never adds columns to a
table that already exists. Later weeks added optional columns to existing
tables, so they are added here with ADD COLUMN IF NOT EXISTS. Every statement
is idempotent (safe on every startup) and never deletes or rewrites data.

Week 11 notes
* appointments: rows that already exist were past visit records, so they get
  status 'completed' and no reminders; new appointments default to
  'scheduled' with reminders on (set by the application).
* medicines: the new brand columns are all NULL for existing medicines, so
  they keep working exactly as before.
"""
from sqlalchemy import text
from sqlalchemy.engine import Engine

_STATEMENTS = [
    # Week 8: doctor organiser
    "ALTER TABLE doctors ADD COLUMN IF NOT EXISTS specialization VARCHAR(120)",
    "ALTER TABLE doctors ADD COLUMN IF NOT EXISTS phone VARCHAR(40)",
    "ALTER TABLE doctors ADD COLUMN IF NOT EXISTS email VARCHAR(255)",
    "ALTER TABLE doctors ADD COLUMN IF NOT EXISTS address VARCHAR(255)",
    "ALTER TABLE doctors ADD COLUMN IF NOT EXISTS notes TEXT",
    # Week 11: prescribed vs purchased brand
    "ALTER TABLE medicines ADD COLUMN IF NOT EXISTS generic_id INTEGER REFERENCES drug_generics(id) ON DELETE SET NULL",
    "ALTER TABLE medicines ADD COLUMN IF NOT EXISTS prescribed_brand_id INTEGER REFERENCES drug_brands(id) ON DELETE SET NULL",
    "ALTER TABLE medicines ADD COLUMN IF NOT EXISTS prescribed_generic_name VARCHAR(200)",
    "ALTER TABLE medicines ADD COLUMN IF NOT EXISTS purchased_brand_id INTEGER REFERENCES drug_brands(id) ON DELETE SET NULL",
    "ALTER TABLE medicines ADD COLUMN IF NOT EXISTS purchased_brand_name VARCHAR(120)",
    "ALTER TABLE medicines ADD COLUMN IF NOT EXISTS purchased_strength VARCHAR(60)",
    # Week 11: appointments and follow-ups
    "ALTER TABLE appointments ADD COLUMN IF NOT EXISTS visit_time TIME",
    "ALTER TABLE appointments ADD COLUMN IF NOT EXISTS clinic VARCHAR(160)",
    "ALTER TABLE appointments ADD COLUMN IF NOT EXISTS location VARCHAR(255)",
    "ALTER TABLE appointments ADD COLUMN IF NOT EXISTS status VARCHAR(12) NOT NULL DEFAULT 'completed'",
    "ALTER TABLE appointments ADD COLUMN IF NOT EXISTS follow_up_date DATE",
    "ALTER TABLE appointments ADD COLUMN IF NOT EXISTS follow_up_time TIME",
    "ALTER TABLE appointments ADD COLUMN IF NOT EXISTS parent_id INTEGER REFERENCES appointments(id) ON DELETE SET NULL",
    "ALTER TABLE appointments ADD COLUMN IF NOT EXISTS remind_day_before BOOLEAN NOT NULL DEFAULT FALSE",
    "ALTER TABLE appointments ADD COLUMN IF NOT EXISTS remind_on_day BOOLEAN NOT NULL DEFAULT FALSE",
    "ALTER TABLE appointments ADD COLUMN IF NOT EXISTS custom_reminder_at TIMESTAMP",
    # Reminder pausing (all NULL = never paused)
    "ALTER TABLE medicines ADD COLUMN IF NOT EXISTS pause_ranges JSON",
]


def apply_light_migrations(engine: Engine) -> None:
    if engine.dialect.name != "postgresql":
        return  # fresh databases (e.g. tests) get the full schema from create_all
    with engine.begin() as connection:
        for statement in _STATEMENTS:
            connection.execute(text(statement))
