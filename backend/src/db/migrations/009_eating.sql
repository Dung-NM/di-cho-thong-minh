-- Ăn uống của từng người: dị ứng, chế độ ăn, món không ăn, ý thích. Người cùng nhà xem được để tránh khi nấu.
CREATE TABLE eating_prefs (
  user_id    BIGINT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  allergies  TEXT[] NOT NULL DEFAULT '{}' CHECK (allergies <@ ARRAY['fish', 'shellfish', 'egg', 'milk', 'soy', 'peanut', 'sesame', 'wheat']),
  diet       VARCHAR(12) CHECK (diet IN ('vegetarian', 'vegan', 'no_beef', 'no_pork')),
  avoid      BIGINT[] NOT NULL DEFAULT '{}', -- món đã xóa khỏi danh mục thì bỏ qua lúc đọc
  taste      VARCHAR(200) NOT NULL DEFAULT '',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
