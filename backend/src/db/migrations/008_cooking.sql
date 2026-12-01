-- Nấu xong thì trừ tủ (FR-14), món thừa (FR-25, BR-12).

-- Một lần nấu. Giữ tên món vì công thức có thể bị xóa sau đó.
CREATE TABLE cooked (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  household_id BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  recipe_id    BIGINT REFERENCES recipes(id) ON DELETE SET NULL,
  name         VARCHAR(100) NOT NULL,
  servings     INTEGER NOT NULL CHECK (servings BETWEEN 1 AND 100),
  user_id      BIGINT REFERENCES users(id) ON DELETE SET NULL,
  cooked_on    DATE NOT NULL,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX cooked_household ON cooked (household_id, cooked_on DESC);

-- Bữa đã nấu thì không tính vào đồ cần mua nữa.
ALTER TABLE meal_plans ADD COLUMN cooked_id BIGINT REFERENCES cooked(id) ON DELETE SET NULL;

-- Lần lấy ra thuộc lần nấu nào, để hoàn tác cả lần nấu một lúc.
ALTER TABLE stock_history ADD COLUMN cooked_id BIGINT REFERENCES cooked(id) ON DELETE CASCADE;
CREATE INDEX stock_history_cooked ON stock_history (cooked_id) WHERE cooked_id IS NOT NULL;

-- Lúc lấy ra món đã quá hạn hay chưa, để biết đồ bỏ đi vì hết hạn.
ALTER TABLE stock_history ADD COLUMN expired BOOLEAN NOT NULL DEFAULT FALSE;
UPDATE stock_history SET expired = TRUE WHERE (taken->>'expires_on')::date < (happened_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date;

-- Món đã nấu còn thừa, tính theo phần ăn; không bao giờ tính vào nguyên liệu (BR-12).
CREATE TABLE leftovers (
  id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  household_id  BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  cooked_id     BIGINT REFERENCES cooked(id) ON DELETE SET NULL,
  name          VARCHAR(100) NOT NULL CHECK (btrim(name) <> ''),
  servings      INTEGER NOT NULL CHECK (servings BETWEEN 1 AND 100),
  location      VARCHAR(10) NOT NULL CHECK (location IN ('cool', 'freezer')),
  stored_on     DATE NOT NULL,
  expires_on    DATE NOT NULL,
  expiry_source VARCHAR(10) NOT NULL CHECK (expiry_source IN ('user', 'estimated')),
  version       INTEGER NOT NULL DEFAULT 1,
  added_by      BIGINT REFERENCES users(id) ON DELETE SET NULL,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX leftovers_household ON leftovers (household_id);

CREATE TABLE leftover_history (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  household_id BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  name         VARCHAR(100) NOT NULL,
  servings     INTEGER NOT NULL CHECK (servings > 0),
  reason       VARCHAR(10) NOT NULL CHECK (reason IN ('used', 'discarded')),
  expired      BOOLEAN NOT NULL DEFAULT FALSE,
  user_id      BIGINT REFERENCES users(id) ON DELETE SET NULL,
  happened_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  taken        JSONB
);
CREATE INDEX leftover_history_household ON leftover_history (household_id, happened_at DESC);
