-- Cấu trúc dữ liệu cho 13 chức năng bắt buộc.
-- Mọi dữ liệu dùng hằng ngày thuộc về một gia đình (household_id).
-- Khóa ngoại tới foods kiểm tra lúc kết thúc giao dịch: xóa một gia đình là xóa cả món riêng
-- lẫn những dòng đang dùng món đó trong cùng một lần, thứ tự nào trước cũng được.

-- ---------- Tài khoản ----------
CREATE TABLE users (
  id                BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name              VARCHAR(50)  NOT NULL CHECK (btrim(name) <> ''),
  email             VARCHAR(254) NOT NULL,
  password_hash     TEXT         NOT NULL,
  system_role       VARCHAR(10)  NOT NULL DEFAULT 'user' CHECK (system_role IN ('user', 'admin')),
  email_verified_at TIMESTAMPTZ,
  created_at        TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX users_email ON users (lower(email));

CREATE TABLE sessions (
  id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash TEXT   NOT NULL UNIQUE,
  expires_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX sessions_user ON sessions (user_id);

-- Mã 6 số gửi qua email để xác minh hoặc đặt lại mật khẩu.
CREATE TABLE email_codes (
  id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  purpose    VARCHAR(10) NOT NULL CHECK (purpose IN ('verify', 'reset')),
  code_hash  TEXT NOT NULL,
  attempts   INTEGER NOT NULL DEFAULT 0 CHECK (attempts >= 0),
  expires_at TIMESTAMPTZ NOT NULL,
  used_at    TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX email_codes_user ON email_codes (user_id, purpose);

-- ---------- Gia đình ----------
CREATE TABLE households (
  id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name       VARCHAR(50) NOT NULL CHECK (btrim(name) <> ''),
  owner_id   BIGINT NOT NULL REFERENCES users(id),
  warn_days  INTEGER NOT NULL DEFAULT 3 CHECK (warn_days BETWEEN 1 AND 14), -- BR-04
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE household_members (
  user_id      BIGINT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE, -- BR-06: tối đa một gia đình
  household_id BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  joined_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX household_members_household ON household_members (household_id);

CREATE TABLE household_invites (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  household_id BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  email        VARCHAR(254) NOT NULL,
  invited_by   BIGINT REFERENCES users(id) ON DELETE SET NULL,
  status       VARCHAR(10) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined', 'cancelled')),
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  decided_at   TIMESTAMPTZ
);
CREATE UNIQUE INDEX household_invites_pending ON household_invites (household_id, lower(email)) WHERE status = 'pending';
CREATE INDEX household_invites_email ON household_invites (lower(email), status);

-- ---------- Danh mục ----------
-- kind = mass (gốc g), volume (gốc ml) có hệ số; kind = count (quả, bó...) không quy đổi chung được.
CREATE TABLE units (
  id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name      VARCHAR(20) NOT NULL CHECK (btrim(name) <> ''),
  kind      VARCHAR(10) NOT NULL CHECK (kind IN ('mass', 'volume', 'count')),
  factor    NUMERIC(12,4) CHECK (factor > 0),
  hidden_at TIMESTAMPTZ, -- BR-08: đang dùng thì chỉ ẩn
  CHECK ((kind = 'count') = (factor IS NULL))
);
CREATE UNIQUE INDEX units_name ON units (lower(btrim(name)));

-- Số ngày bảo quản để trống nghĩa là không có gợi ý cho nơi cất đó.
CREATE TABLE categories (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name         VARCHAR(50) NOT NULL CHECK (btrim(name) <> ''),
  art          VARCHAR(30), -- tên hình có sẵn trong app
  needs_expiry BOOLEAN NOT NULL DEFAULT TRUE,
  days_cool    INTEGER CHECK (days_cool > 0),
  days_freezer INTEGER CHECK (days_freezer > 0),
  days_pantry  INTEGER CHECK (days_pantry > 0),
  hidden_at    TIMESTAMPTZ
);
CREATE UNIQUE INDEX categories_name ON categories (lower(btrim(name)));

CREATE TABLE foods (
  id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  household_id     BIGINT REFERENCES households(id) ON DELETE CASCADE, -- NULL = danh mục chung (BR-14)
  category_id      BIGINT NOT NULL REFERENCES categories(id),
  unit_id          BIGINT NOT NULL REFERENCES units(id),
  name             VARCHAR(80) NOT NULL CHECK (btrim(name) <> ''),
  art              VARCHAR(30),
  default_location VARCHAR(10) NOT NULL DEFAULT 'cool' CHECK (default_location IN ('cool', 'freezer', 'pantry')),
  needs_expiry     BOOLEAN,                        -- NULL = theo loại (BR-10)
  own_days         BOOLEAN NOT NULL DEFAULT FALSE, -- TRUE = dùng ba cột dưới thay cho của loại
  days_cool        INTEGER CHECK (days_cool > 0),
  days_freezer     INTEGER CHECK (days_freezer > 0),
  days_pantry      INTEGER CHECK (days_pantry > 0),
  hidden_at        TIMESTAMPTZ,
  created_by       BIGINT REFERENCES users(id) ON DELETE SET NULL,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX foods_name ON foods (COALESCE(household_id, 0), lower(btrim(name)));

-- Quy đổi riêng từng món cho đơn vị đếm: 1 củ hành tây khoảng 150 g -> (hành tây, củ, mass, 150).
CREATE TABLE food_conversions (
  food_id BIGINT NOT NULL REFERENCES foods(id) ON DELETE CASCADE,
  unit_id BIGINT NOT NULL REFERENCES units(id),
  kind    VARCHAR(10) NOT NULL CHECK (kind IN ('mass', 'volume')),
  factor  NUMERIC(12,4) NOT NULL CHECK (factor > 0),
  PRIMARY KEY (food_id, unit_id)
);

-- ---------- Đi chợ ----------
CREATE TABLE shopping_lists (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  household_id BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  name         VARCHAR(80) NOT NULL CHECK (btrim(name) <> ''),
  starts_on    DATE NOT NULL,
  ends_on      DATE NOT NULL,
  status       VARCHAR(10) NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'shopping', 'done', 'cancelled')), -- BR-07
  from_plan    BOOLEAN NOT NULL DEFAULT FALSE,
  created_by   BIGINT REFERENCES users(id) ON DELETE SET NULL,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  closed_at    TIMESTAMPTZ,
  CHECK (ends_on >= starts_on)
);
CREATE INDEX shopping_lists_household ON shopping_lists (household_id, starts_on DESC);

CREATE TABLE shopping_items (
  id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  list_id         BIGINT NOT NULL REFERENCES shopping_lists(id) ON DELETE CASCADE,
  food_id         BIGINT NOT NULL REFERENCES foods(id) DEFERRABLE INITIALLY DEFERRED,
  quantity        NUMERIC(12,3) NOT NULL CHECK (quantity > 0), -- BR-01
  unit_id         BIGINT NOT NULL REFERENCES units(id),
  bought_quantity NUMERIC(12,3) CHECK (bought_quantity > 0),
  price           NUMERIC(12,0) CHECK (price >= 0), -- đồng, không bắt buộc
  bought_by       BIGINT REFERENCES users(id) ON DELETE SET NULL,
  bought_at       TIMESTAMPTZ,
  CHECK ((bought_at IS NULL) = (bought_quantity IS NULL))
);
CREATE INDEX shopping_items_list ON shopping_items (list_id);

-- ---------- Tủ lạnh ----------
CREATE TABLE fridge_items (
  id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  household_id     BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  food_id          BIGINT NOT NULL REFERENCES foods(id) DEFERRABLE INITIALLY DEFERRED,
  quantity         NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  unit_id          BIGINT NOT NULL REFERENCES units(id),
  location         VARCHAR(10) NOT NULL CHECK (location IN ('cool', 'freezer', 'pantry')),
  expires_on       DATE,        -- để trống được với món không cần hạn
  expiry_source    VARCHAR(10) CHECK (expiry_source IN ('user', 'estimated')), -- BR-09: nhãn "ước tính"
  shopping_item_id BIGINT REFERENCES shopping_items(id) ON DELETE SET NULL, -- để bỏ đánh dấu đúng phần đã cộng (BR-13)
  version          INTEGER NOT NULL DEFAULT 1, -- chống hai người sửa đè lên nhau
  added_by         BIGINT REFERENCES users(id) ON DELETE SET NULL,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK ((expires_on IS NULL) = (expiry_source IS NULL))
);
CREATE INDEX fridge_items_household ON fridge_items (household_id, expires_on);
CREATE UNIQUE INDEX fridge_items_shopping ON fridge_items (shopping_item_id) WHERE shopping_item_id IS NOT NULL;

CREATE TABLE stock_history (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  household_id BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  food_id      BIGINT NOT NULL REFERENCES foods(id) DEFERRABLE INITIALLY DEFERRED,
  quantity     NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  unit_id      BIGINT NOT NULL REFERENCES units(id),
  reason       VARCHAR(10) NOT NULL CHECK (reason IN ('used', 'discarded')),
  user_id      BIGINT REFERENCES users(id) ON DELETE SET NULL,
  happened_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX stock_history_household ON stock_history (household_id, happened_at DESC);

-- ---------- Bữa ăn ----------
CREATE TABLE recipes (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  household_id BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  name         VARCHAR(100) NOT NULL CHECK (btrim(name) <> ''),
  servings     INTEGER NOT NULL CHECK (servings BETWEEN 1 AND 100),
  steps        TEXT NOT NULL DEFAULT '', -- chữ thường, mỗi dòng một bước
  created_by   BIGINT REFERENCES users(id) ON DELETE SET NULL,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX recipes_household ON recipes (household_id);

CREATE TABLE recipe_ingredients (
  recipe_id BIGINT NOT NULL REFERENCES recipes(id) ON DELETE CASCADE,
  position  INTEGER NOT NULL,
  food_id   BIGINT NOT NULL REFERENCES foods(id) DEFERRABLE INITIALLY DEFERRED,
  quantity  NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  unit_id   BIGINT NOT NULL REFERENCES units(id),
  PRIMARY KEY (recipe_id, position)
);

CREATE TABLE meal_plans (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  household_id BIGINT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  plan_date    DATE NOT NULL,
  meal         VARCHAR(10) NOT NULL CHECK (meal IN ('breakfast', 'lunch', 'dinner')),
  recipe_id    BIGINT NOT NULL REFERENCES recipes(id) ON DELETE CASCADE,
  servings     INTEGER NOT NULL CHECK (servings BETWEEN 1 AND 100),
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX meal_plans_household ON meal_plans (household_id, plan_date);

-- ---------- Thông báo ----------
CREATE TABLE notifications (
  id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id  BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  kind     VARCHAR(20) NOT NULL CHECK (kind IN ('expiry')),
  for_date DATE NOT NULL,
  body     TEXT NOT NULL,
  sent_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, kind, for_date) -- BR-11: mỗi người tối đa một thông báo mỗi ngày
);
