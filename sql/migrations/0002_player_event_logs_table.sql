-- From server/utils/sql/git/required/2025_07_05_player_event_logs_table.sql (not in the alkabor
-- dump yet), made safe to run twice: CREATE INDEX IF NOT EXISTS.
ALTER TABLE player_event_logs ROW_FORMAT=COMPRESSED;
CREATE INDEX IF NOT EXISTS idx_event_type_char_id ON player_event_logs (event_type_id, character_id);
