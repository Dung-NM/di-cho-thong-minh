-- Tài khoản bị khóa thì không đăng nhập được, phiên đang mở cũng mất hiệu lực.
ALTER TABLE users ADD COLUMN locked_at TIMESTAMPTZ;
