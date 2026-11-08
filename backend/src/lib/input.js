// Đọc và kiểm tra dữ liệu gửi lên. Sai thì ném lỗi kèm tên ô để app báo đúng chỗ.
import { fail } from './errors.js';

const raw = (body, field) => (typeof body?.[field] === 'string' ? body[field] : '');

export function readText(body, field, { max, empty, tooLong }) {
  const value = raw(body, field).normalize('NFC').replace(/\s+/g, ' ').trim();
  if (!value) fail(400, 'invalid', empty, field);
  if ([...value].length > max) fail(400, 'invalid', tooLong ?? `Tối đa ${max} ký tự`, field);
  return value;
}

export function readEmail(body, field = 'email') {
  const value = raw(body, field).trim().toLowerCase();
  if (value.length > 254 || !/^[^\s@]+@[^\s@.]+(\.[^\s@.]+)+$/.test(value)) fail(400, 'invalid', 'Email chưa đúng, ví dụ ten@gmail.com', field);
  return value;
}

/** Mật khẩu mới: không cắt khoảng trắng, chỉ đưa về cùng một cách ghi dấu tiếng Việt. */
export function readNewPassword(body, field = 'password') {
  const value = raw(body, field).normalize('NFC');
  if ([...value].length < 8) fail(400, 'invalid', 'Mật khẩu cần ít nhất 8 ký tự', field);
  if (value.length > 200) fail(400, 'invalid', 'Mật khẩu dài quá, tối đa 200 ký tự', field);
  return value;
}

/** Mật khẩu để đối chiếu: sai kiểu gì cũng chỉ là "không khớp". */
export const readPassword = (body, field = 'password') => raw(body, field).normalize('NFC').slice(0, 200);

export function readCode(body, field = 'code') {
  const value = raw(body, field).trim();
  if (!/^\d{6}$/.test(value)) fail(400, 'invalid', 'Mã gồm 6 chữ số', field);
  return value;
}

export function readId(value) {
  const id = Number(value);
  if (!Number.isSafeInteger(id) || id <= 0) fail(404, 'not_found', 'Không tìm thấy');
  return id;
}

export function readBool(body, field) {
  if (typeof body?.[field] !== 'boolean') fail(400, 'invalid', 'Thiếu lựa chọn có hoặc không', field);
  return body[field];
}

export function readChoice(body, field, choices, message) {
  if (!choices.includes(body?.[field])) fail(400, 'invalid', message, field);
  return body[field];
}

/** Hệ số quy đổi, giữ 4 chữ số lẻ như trong cơ sở dữ liệu. */
export function readFactor(value, field) {
  const n = typeof value === 'number' && Number.isFinite(value) ? Math.round(value * 10_000) / 10_000 : 0;
  if (n <= 0) fail(400, 'invalid', 'Hệ số phải lớn hơn 0', field);
  if (n > 1_000_000) fail(400, 'invalid', 'Hệ số lớn quá, tối đa 1.000.000', field);
  return n;
}
