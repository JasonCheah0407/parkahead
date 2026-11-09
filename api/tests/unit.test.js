const { normalizePlate, isValidPlate } = require('../src/utils/plate');
const { parseId } = require('../src/utils/params');
const { assertSecrets } = require('../src/config/secrets');
const weather = require('../src/services/weatherService');
const { toSql, inMY } = require('../src/utils/time');

describe('plate helpers', () => {
  test.each([
    ['wxy 1234', 'WXY1234'],
    ['abc-123', 'ABC123'],
    ['  w 1 ', 'W1']
  ])('normalises %p to %p', (input, expected) => {
    expect(normalizePlate(input)).toBe(expected);
  });

  test.each(['WXY1234', 'AB', 'A1B2C3D4E5'])('accepts %p', (p) => expect(isValidPlate(p)).toBe(true));
  test.each(['A', 'ABCDEFGHIJK', 'AB$12', "A'; DROP TABLE users;--", ''])('rejects %p', (p) =>
    expect(isValidPlate(p)).toBe(false)
  );
});

describe('parseId', () => {
  test('accepts positive integers', () => expect(parseId('42')).toBe(42));
  test.each(['0', '-1', '1.5', 'abc', '', undefined])('rejects %p', (v) => expect(() => parseId(v)).toThrow());
});

describe('JWT secret guard', () => {
  test('rejects missing, default and short secrets', () => {
    expect(() => assertSecrets({})).toThrow(/not set/);
    expect(() => assertSecrets({ JWT_SECRET: 'change_me' })).toThrow(/too weak/);
    expect(() => assertSecrets({ JWT_SECRET: 'short' })).toThrow(/too weak/);
  });
  test('accepts a long random secret', () => {
    expect(() => assertSecrets({ JWT_SECRET: 'x'.repeat(40) })).not.toThrow();
  });
});

describe('weather alertable codes', () => {
  test.each([200, 231, 300, 500, 531])('%i (storm/drizzle/rain) is alertable', (c) =>
    expect(weather.isAlertable(c)).toBe(true)
  );
  test.each([600, 701, 800, 804])('%i is not alertable', (c) => expect(weather.isAlertable(c)).toBe(false));
});

describe('time helpers', () => {
  test('MySQL datetimes are stored in UTC', () => {
    // 08:00 in Kuala Lumpur (UTC+8) is 00:00 UTC
    expect(toSql(inMY('2026-08-10T08:00:00+08:00'))).toBe('2026-08-10 00:00:00');
  });
});
