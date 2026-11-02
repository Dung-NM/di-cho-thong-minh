import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mergeLines, toBase } from '../src/rules/units.js';
import { addDays, daysBetween, estimateExpiry, expiryStatus, today, usableOn } from '../src/rules/expiry.js';

const g = { id: 1, kind: 'mass', factor: 1 };
const kg = { id: 2, kind: 'mass', factor: 1000 };
const ml = { id: 3, kind: 'volume', factor: 1 };
const cu = { id: 4, kind: 'count', factor: null };
const qua = { id: 5, kind: 'count', factor: null };
const onion = [{ unitId: 4, kind: 'mass', factor: 150 }];

test('BR-01: số lượng 0, âm hoặc không phải số thì báo lỗi', () => {
  for (const q of [0, -1, NaN, undefined]) assert.throws(() => toBase(q, g), /lớn hơn 0/);
});

test('BR-02: 1 kg và 200 g gộp thành 1.200 g', () => {
  assert.deepEqual(mergeLines([{ foodId: 9, quantity: 1, unit: kg }, { foodId: 9, quantity: 200, unit: g }]), [{ foodId: 9, quantity: 1200, base: 'mass' }]);
});

test('BR-02: không quy đổi được thì giữ hai dòng', () => {
  const out = mergeLines([{ foodId: 9, quantity: 2, unit: cu }, { foodId: 9, quantity: 300, unit: g }]);
  assert.equal(out.length, 2);
  assert.deepEqual(out.map((x) => x.base), ['unit:4', 'mass']);
});

test('BR-02: hai đơn vị đếm khác nhau, hoặc g và ml, không gộp', () => {
  assert.equal(mergeLines([{ foodId: 9, quantity: 1, unit: cu }, { foodId: 9, quantity: 1, unit: qua }]).length, 2);
  assert.equal(mergeLines([{ foodId: 9, quantity: 1, unit: g }, { foodId: 9, quantity: 1, unit: ml }]).length, 2);
});

test('BR-02: khác món thì không gộp dù cùng đơn vị', () => {
  assert.equal(mergeLines([{ foodId: 1, quantity: 1, unit: g }, { foodId: 2, quantity: 1, unit: g }]).length, 2);
});

test('có quy đổi riêng: 2 củ hành tây gộp với 100 g thành 400 g', () => {
  assert.deepEqual(
    mergeLines([{ foodId: 9, quantity: 2, unit: cu, conversions: onion }, { foodId: 9, quantity: 100, unit: g, conversions: onion }]),
    [{ foodId: 9, quantity: 400, base: 'mass' }],
  );
});

test('cộng số lẻ không bị sai số dấu phẩy động', () => {
  assert.equal(mergeLines([{ foodId: 1, quantity: 0.1, unit: cu }, { foodId: 1, quantity: 0.2, unit: cu }])[0].quantity, 0.3);
});

test('cộng ngày qua cuối tháng, cuối năm, năm nhuận', () => {
  assert.equal(addDays('2026-12-30', 3), '2027-01-02');
  assert.equal(addDays('2028-02-28', 1), '2028-02-29');
  assert.equal(daysBetween('2026-12-31', '2027-01-01'), 1);
  for (const bad of ['2026-02-30', '30/12/2026', '', null]) assert.throws(() => addDays(bad, 1), /không hợp lệ/);
});

test('hôm nay tính theo giờ Việt Nam', () => {
  assert.equal(today(new Date('2026-12-27T16:59:00Z')), '2026-12-27');
  assert.equal(today(new Date('2026-12-27T17:00:00Z')), '2026-12-28');
});

const meat = { needs_expiry: true, days_cool: 3, days_freezer: 90, days_pantry: null };
const spice = { needs_expiry: false, days_cool: null, days_freezer: null, days_pantry: null };
const plain = { needs_expiry: null, own_days: false };

test('BR-09: thịt để ngăn mát được 3 ngày thì hạn là 3 ngày sau', () => {
  assert.equal(estimateExpiry(plain, meat, 'cool', '2026-12-27'), '2026-12-30');
  assert.equal(estimateExpiry(plain, meat, 'freezer', '2026-12-27'), '2027-03-27');
});

test('BR-09: nơi cất không có số ngày thì không gợi ý; nơi cất lạ thì báo lỗi', () => {
  assert.equal(estimateExpiry(plain, meat, 'pantry', '2026-12-27'), null);
  assert.throws(() => estimateExpiry(plain, meat, 'balcony', '2026-12-27'), /Nơi cất/);
});

test('số ngày riêng của món thay cho số ngày của loại', () => {
  assert.equal(estimateExpiry({ needs_expiry: null, own_days: true, days_cool: 1 }, meat, 'cool', '2026-12-27'), '2026-12-28');
});

test('BR-10: món không cần hạn thì không gợi ý, và cài đặt của món thắng cài đặt của loại', () => {
  assert.equal(estimateExpiry(plain, spice, 'pantry', '2026-12-27'), null);
  assert.equal(estimateExpiry({ needs_expiry: false, own_days: false }, meat, 'cool', '2026-12-27'), null);
  assert.equal(estimateExpiry({ needs_expiry: true, own_days: true, days_pantry: 5 }, spice, 'pantry', '2026-12-27'), '2027-01-01');
});

test('BR-04: các mốc quá hạn và sắp hết hạn với ngưỡng 3 ngày', () => {
  const at = (d) => expiryStatus(d, 3, '2026-12-27');
  assert.equal(at('2026-12-26'), 'expired');
  assert.equal(at('2026-12-27'), 'expiring');
  assert.equal(at('2026-12-30'), 'expiring');
  assert.equal(at('2026-12-31'), 'fresh');
  assert.equal(at(null), 'none');
});

test('BR-05: so hạn với ngày nấu, không phải hôm nay', () => {
  assert.equal(usableOn('2026-12-29', '2026-12-29'), true);
  assert.equal(usableOn('2026-12-29', '2027-01-01'), false);
  assert.equal(usableOn(null, '2027-01-01'), true);
});
