// Capture every email the server tries to send
jest.mock('nodemailer', () => {
  const sendMail = jest.fn().mockResolvedValue({});
  return { createTransport: jest.fn(() => ({ sendMail })), __sendMail: sendMail };
});

const jwt = require('jsonwebtoken');
const nodemailer = require('nodemailer');
const { api, pool, bearer, rand, registerDriver, cleanup } = require('./helpers');

const sendMail = nodemailer.__sendMail;
const forgot = (email) => api().post('/auth/forgot-password').send({ email });
const reset = (email, code, new_password) => api().post('/auth/reset-password').send({ email, code, new_password });
const login = (email, password) => api().post('/auth/login').send({ email, password });

const lastMail = () => sendMail.mock.calls[sendMail.mock.calls.length - 1]?.[0];
const codeFrom = (mail) => /code is (\d{6})/.exec(mail.text)[1];
const NEW_PW = 'Brand-New-Pw1';

// Pretend the 60-second wait before another code has passed
const ageCodes = (userId) =>
  pool.query('UPDATE password_resets SET created_at = DATE_SUB(created_at, INTERVAL 5 MINUTE) WHERE user_id = ?', [userId]);

// Ask for a code for this user and read it from the "email"
async function getCode(user) {
  await ageCodes(user.id);
  sendMail.mockClear();
  const res = await forgot(user.email);
  expect(res.status).toBe(200);
  expect(sendMail).toHaveBeenCalledTimes(1);
  return codeFrom(lastMail());
}

const smtp = { SMTP_HOST: 'smtp.test', SMTP_PORT: '587', SMTP_USER: 'u', SMTP_PASS: 'p', MAIL_FROM: 'ParkAhead <no-reply@test>' };
const saved = {};

beforeAll(() => {
  for (const k of Object.keys(smtp)) {
    saved[k] = process.env[k];
    process.env[k] = smtp[k];
  }
});

beforeEach(() => sendMail.mockClear());

afterAll(async () => {
  for (const k of Object.keys(smtp)) {
    if (saved[k] === undefined) delete process.env[k];
    else process.env[k] = saved[k];
  }
  await cleanup();
  await pool.end();
});

describe('POST /auth/forgot-password', () => {
  let user;
  beforeAll(async () => {
    user = await registerDriver();
  });

  test('an unknown email gets the same answer and no email is sent', async () => {
    const known = await forgot(user.email);
    sendMail.mockClear();
    const unknown = await forgot(`nobody_${rand().toLowerCase()}@test.local`);
    expect(unknown.status).toBe(200);
    expect(unknown.body).toEqual(known.body);
    expect(sendMail).not.toHaveBeenCalled();
  });

  test('a known email gets a 6-digit code by email, and only a hash of it is stored', async () => {
    await ageCodes(user.id);
    sendMail.mockClear();
    const res = await forgot(user.email.toUpperCase()); // email matching ignores case
    expect(res.status).toBe(200);
    expect(sendMail).toHaveBeenCalledTimes(1);
    const mail = lastMail();
    expect(mail.to).toBe(user.email);
    expect(mail.subject).toMatch(/reset code/i);
    const code = codeFrom(mail);
    expect(code).toMatch(/^\d{6}$/);

    const [rows] = await pool.query('SELECT code_hash FROM password_resets WHERE user_id = ? ORDER BY id DESC LIMIT 1', [user.id]);
    expect(rows[0].code_hash).not.toContain(code);
    expect(rows[0].code_hash).toMatch(/^\$2[aby]\$/); // a bcrypt hash
  });

  test('asking again within a minute sends nothing more', async () => {
    await ageCodes(user.id);
    await forgot(user.email);
    sendMail.mockClear();
    const again = await forgot(user.email);
    expect(again.status).toBe(200);
    expect(sendMail).not.toHaveBeenCalled();
  });

  test('a new code cancels the earlier one', async () => {
    const first = await getCode(user);
    const second = await getCode(user);
    expect((await reset(user.email, first, NEW_PW)).status).toBe(400);
    expect((await reset(user.email, second, 'Another-Pw-2')).status).toBe(200);
  });

  test('an invalid email is a 400', async () => {
    expect((await forgot('not-an-email')).status).toBe(400);
    expect((await api().post('/auth/forgot-password').send({})).status).toBe(400);
  });

  test('a mail server failure does not break the request', async () => {
    await ageCodes(user.id);
    sendMail.mockRejectedValueOnce(new Error('SMTP down'));
    const errors = jest.spyOn(console, 'error').mockImplementation(() => {});
    const res = await forgot(user.email);
    expect(res.status).toBe(200);
    await new Promise((r) => setImmediate(r)); // let the background send finish
    errors.mockRestore();
  });
});

describe('POST /auth/reset-password', () => {
  let user;
  beforeEach(async () => {
    user = await registerDriver();
  });

  test('the right code changes the password: the old one stops working, the new one works', async () => {
    const code = await getCode(user);
    sendMail.mockClear();
    const res = await reset(user.email, code, NEW_PW);
    expect(res.status).toBe(200);
    expect((await login(user.email, user.password)).status).toBe(401);
    expect((await login(user.email, NEW_PW)).status).toBe(200);
    expect(sendMail.mock.calls.some(([m]) => /was changed/i.test(m.subject))).toBe(true); // a heads-up email
  });

  test('a code works once', async () => {
    const code = await getCode(user);
    expect((await reset(user.email, code, NEW_PW)).status).toBe(200);
    expect((await reset(user.email, code, 'Third-Pw-3')).status).toBe(400);
  });

  test('a wrong code, an unknown email and a missing code all give the same answer', async () => {
    const code = await getCode(user);
    const wrong = await reset(user.email, code === '000000' ? '111111' : '000000', NEW_PW);
    const unknown = await reset(`ghost_${rand().toLowerCase()}@test.local`, '123456', NEW_PW);
    const other = await registerDriver(); // never asked for a code
    const none = await reset(other.email, '123456', NEW_PW);
    for (const r of [wrong, unknown, none]) expect(r.status).toBe(400);
    expect(unknown.body).toEqual(wrong.body);
    expect(none.body).toEqual(wrong.body);
  });

  test('an expired code is refused', async () => {
    const code = await getCode(user);
    await pool.query('UPDATE password_resets SET expires_at = DATE_SUB(UTC_TIMESTAMP(), INTERVAL 1 MINUTE) WHERE user_id = ?', [user.id]);
    expect((await reset(user.email, code, NEW_PW)).status).toBe(400);
  });

  test('five wrong guesses kill the code, even if the next one is right', async () => {
    const code = await getCode(user);
    const wrong = code === '000000' ? '111111' : '000000';
    for (let i = 0; i < 5; i++) expect((await reset(user.email, wrong, NEW_PW)).status).toBe(400);
    expect((await reset(user.email, code, NEW_PW)).status).toBe(400);
    expect((await login(user.email, user.password)).status).toBe(200); // password unchanged
  });

  test('bad input is a 400: short password, code that is not 6 digits', async () => {
    const code = await getCode(user);
    expect((await reset(user.email, code, 'short')).status).toBe(400);
    expect((await reset(user.email, '12ab56', NEW_PW)).status).toBe(400);
    expect((await reset(user.email, '12345', NEW_PW)).status).toBe(400);
    // a failed validation does not spend the code
    expect((await reset(user.email, code, NEW_PW)).status).toBe(200);
  });

  test('every earlier login stops working after a reset', async () => {
    const before = await login(user.email, user.password);
    expect((await api().get('/auth/me').set(bearer(before.body.token))).status).toBe(200);

    const code = await getCode(user);
    await reset(user.email, code, NEW_PW);

    expect((await api().get('/auth/me').set(bearer(before.body.token))).status).toBe(401);
    expect((await api().get('/auth/me').set(bearer(user.token))).status).toBe(401); // the token from registration too
    const fresh = await login(user.email, NEW_PW);
    expect((await api().get('/auth/me').set(bearer(fresh.body.token))).status).toBe(200);
  });

  test('officers can reset their password too', async () => {
    await pool.query("UPDATE users SET role = 'officer' WHERE id = ?", [user.id]);
    const code = await getCode(user);
    expect((await reset(user.email, code, NEW_PW)).status).toBe(200);
    const res = await login(user.email, NEW_PW);
    expect(res.body.user.role).toBe('officer');
  });
});

describe('token checks in the auth middleware', () => {
  let user;
  beforeAll(async () => {
    user = await registerDriver();
  });

  test('an older token with no version still works until the first reset', async () => {
    const legacy = jwt.sign({ id: user.id, role: 'driver' }, process.env.JWT_SECRET, { algorithm: 'HS256' });
    expect((await api().get('/auth/me').set(bearer(legacy))).status).toBe(200);
  });

  test('a token with the wrong version is refused', async () => {
    const stale = jwt.sign({ id: user.id, role: 'driver', v: 99 }, process.env.JWT_SECRET, { algorithm: 'HS256' });
    expect((await api().get('/auth/me').set(bearer(stale))).status).toBe(401);
  });

  test('the role comes from the account, not from the token', async () => {
    const lying = jwt.sign({ id: user.id, role: 'officer', v: 0 }, process.env.JWT_SECRET, { algorithm: 'HS256' });
    expect((await api().get('/enforcement/payments').set(bearer(lying))).status).toBe(403);
  });

  test('a token for a deleted account is refused', async () => {
    const ghost = jwt.sign({ id: 99999999, role: 'driver', v: 0 }, process.env.JWT_SECRET, { algorithm: 'HS256' });
    expect((await api().get('/auth/me').set(bearer(ghost))).status).toBe(401);
  });
});

describe('limits and set-up', () => {
  test('asking for codes has no per-network limit: many requests in a row all get answered', async () => {
    process.env.TEST_RATE_LIMIT = '1'; // limits switched on, to prove this route is not one of them
    try {
      for (let i = 0; i < 8; i++) {
        const res = await forgot(`many_${rand().toLowerCase()}@test.local`);
        expect(res.status).toBe(200);
      }
    } finally {
      delete process.env.TEST_RATE_LIMIT;
    }
  });

  test('without SMTP settings nothing is sent, the answer is unchanged, and a warning is logged', async () => {
    const user = await registerDriver();
    const keep = process.env.SMTP_HOST;
    delete process.env.SMTP_HOST;
    const warn = jest.spyOn(console, 'warn').mockImplementation(() => {});
    const res = await forgot(user.email);
    process.env.SMTP_HOST = keep;
    expect(res.status).toBe(200);
    expect(sendMail).not.toHaveBeenCalled();
    expect(warn).toHaveBeenCalled();
    warn.mockRestore();
  });

  test('in demo mode the code is also printed when the mail server rejects the send', async () => {
    const user = await registerDriver();
    await ageCodes(user.id);
    process.env.DEMO_MODE = 'true';
    sendMail.mockRejectedValueOnce(new Error('Invalid login'));
    const log = jest.spyOn(console, 'log').mockImplementation(() => {});
    const err = jest.spyOn(console, 'error').mockImplementation(() => {});
    const res = await forgot(user.email);
    await new Promise((r) => setImmediate(r)); // let the background send finish
    process.env.DEMO_MODE = 'false';
    expect(res.status).toBe(200);
    const line = log.mock.calls.map((c) => c.join(' ')).find((l) => l.includes('[mail:demo]'));
    log.mockRestore();
    err.mockRestore();
    expect(line).toMatch(/reset code for .* is \d{6}/);
    // outside demo mode a failed send prints no code
    await ageCodes(user.id);
    const log2 = jest.spyOn(console, 'log').mockImplementation(() => {});
    jest.spyOn(console, 'error').mockImplementation(() => {});
    sendMail.mockRejectedValueOnce(new Error('Invalid login'));
    await forgot(user.email);
    await new Promise((r) => setImmediate(r));
    expect(log2.mock.calls.some((c) => c.join(' ').includes('[mail:demo]'))).toBe(false);
    log2.mockRestore();
    console.error.mockRestore?.();
  });

  test('in demo mode the code is printed in the server console when email is not set up', async () => {
    const user = await registerDriver();
    const keep = process.env.SMTP_HOST;
    delete process.env.SMTP_HOST;
    process.env.DEMO_MODE = 'true';
    const log = jest.spyOn(console, 'log').mockImplementation(() => {});
    const res = await forgot(user.email);
    process.env.DEMO_MODE = 'false';
    process.env.SMTP_HOST = keep;
    expect(res.status).toBe(200);
    const line = log.mock.calls.map((c) => c.join(' ')).find((l) => l.includes('[mail:demo]'));
    log.mockRestore();
    expect(line).toMatch(/reset code for .* is \d{6}/);
    // and that code really works
    const code = /is (\d{6})/.exec(line)[1];
    expect((await reset(user.email, code, NEW_PW)).status).toBe(200);
  });
});
