require('ts-node/register/transpile-only');
require('reflect-metadata');
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { ConfigService } = require('@nestjs/config');
const { SmsService } = require('../src/modules/sms/sms.service');

for (const environment of ['development', 'production', 'test']) {
  test(`OTP console visibility is restricted to development (${environment})`, async () => {
    const service = new SmsService(new ConfigService({ NODE_ENV: environment, SMS_TRANSPORT: 'console' }));
    const messages = [];
    service.logger = { log: (message) => messages.push(message), warn: (message) => messages.push(message), error: (message) => messages.push(message) };
    const sent = await service.sendOtp('09123456789', '123456');
    const codeVisible = messages.some((message) => message.includes('123456'));
    assert.equal(codeVisible, environment === 'development');
    assert.equal(sent, environment !== 'production');
  });
}
