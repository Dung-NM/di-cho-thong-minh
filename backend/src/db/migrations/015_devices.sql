-- Điện thoại nhận thông báo đẩy. Gắn với phiên đăng nhập: đăng xuất, đổi mật khẩu hay xóa tài khoản là thôi nhận.
CREATE TABLE devices (
  push_token TEXT PRIMARY KEY,
  session_id BIGINT NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX devices_session ON devices (session_id);
