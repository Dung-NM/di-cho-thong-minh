-- Tủ lạnh (FR-07, FR-08, FR-20, FR-21).

-- Ngày cất vào nơi đang để: gốc để tính hạn ước tính. Đổi nơi cất thì tính lại từ ngày đổi (BR-09).
ALTER TABLE fridge_items ADD COLUMN stored_on DATE NOT NULL DEFAULT CURRENT_DATE;
ALTER TABLE fridge_items ALTER COLUMN stored_on DROP DEFAULT;

-- Nguyên dòng đã lấy ra khỏi tủ, để hoàn tác thì món về đúng như cũ.
ALTER TABLE stock_history ADD COLUMN taken JSONB;

-- Lần cất gần nhất của từng món trong một nhà: xếp mục "Hay mua" và điền sẵn cho lần sau (FR-20).
CREATE TABLE household_usuals (
  household_id BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  food_id      BIGINT NOT NULL REFERENCES foods(id) ON DELETE CASCADE,
  times        INTEGER NOT NULL DEFAULT 1,
  quantity     NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  unit_id      BIGINT NOT NULL REFERENCES units(id) ON DELETE CASCADE,
  location     VARCHAR(10) NOT NULL CHECK (location IN ('cool', 'freezer', 'pantry')),
  last_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (household_id, food_id)
);

-- Mã của những lần gửi đã làm xong: mạng chập chờn, app gửi lại thì không cất hai lần.
CREATE TABLE done_requests (
  household_id BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  key          VARCHAR(64) NOT NULL,
  done_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (household_id, key)
);

-- Món thông dụng, hiện trong "Hay mua" khi nhà chưa cất đủ nhiều món.
ALTER TABLE foods ADD COLUMN common_rank SMALLINT;
UPDATE foods f SET common_rank = v.rank
  FROM (VALUES (1, 'trung'), (2, 'raumuong'), (3, 'thitbo'), (4, 'cachua'), (5, 'sua'), (6, 'chuoi'), (7, 'hanhla'), (8, 'dauphu'),
               (9, 'bachi'), (10, 'cam'), (11, 'caingot'), (12, 'toi')) AS v(rank, art)
 WHERE f.art = v.art AND f.household_id IS NULL;
