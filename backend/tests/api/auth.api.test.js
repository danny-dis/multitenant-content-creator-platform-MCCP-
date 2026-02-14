const request = require('supertest');
const app = require('../../src/app');
const { createTestUser, createTestTenant } = require('../fixtures/user.fixture');

describe('Authentication API', () => {
  let testTenant;

  beforeAll(async () => {
    testTenant = await createTestTenant();
  });

  describe('POST /api/auth/login', () => {
    it('should return 200 and token for valid credentials', async () => {
      const response = await request(app)
        .post('/api/auth/login')
        .send({
          email: 'test@example.com',
          password: 'password123',
          tenantId: testTenant.id
        });

      expect(response.status).toBe(200);
      expect(response.body).toHaveProperty('token');
      expect(response.body).toHaveProperty('refreshToken');
      expect(response.body.user).toHaveProperty('id');
    });

    it('should return 401 for invalid credentials', async () => {
      const response = await request(app)
        .post('/api/auth/login')
        .send({
          email: 'test@example.com',
          password: 'wrongpassword',
          tenantId: testTenant.id
        });

      expect(response.status).toBe(401);
      expect(response.body).toHaveProperty('error');
    });

    it('should return 400 for missing email', async () => {
      const response = await request(app)
        .post('/api/auth/login')
        .send({
          password: 'password123',
          tenantId: testTenant.id
        });

      expect(response.status).toBe(400);
    });

    it('should enforce rate limiting', async () => {
      const requests = [];
      for (let i = 0; i < 6; i++) {
        requests.push(
          request(app)
            .post('/api/auth/login')
            .send({
              email: 'test@example.com',
              password: 'wrongpassword',
              tenantId: testTenant.id
            })
        );
      }

      const responses = await Promise.all(requests);
      const rateLimitedResponses = responses.filter(r => r.status === 429);
      expect(rateLimitedResponses.length).toBeGreaterThan(0);
    });
  });

  describe('POST /api/auth/otp/request', () => {
    it('should send OTP to valid phone number', async () => {
      const response = await request(app)
        .post('/api/auth/otp/request')
        .send({
          phoneNumber: '+254712345678',
          tenantId: testTenant.id
        });

      expect(response.status).toBe(200);
      expect(response.body).toHaveProperty('message');
    });

    it('should return 400 for invalid phone format', async () => {
      const response = await request(app)
        .post('/api/auth/otp/request')
        .send({
          phoneNumber: 'invalid',
          tenantId: testTenant.id
        });

      expect(response.status).toBe(400);
    });

    it('should return 400 for non-MPesa number', async () => {
      const response = await request(app)
        .post('/api/auth/otp/request')
        .send({
          phoneNumber: '+1234567890',
          tenantId: testTenant.id
        });

      expect(response.status).toBe(400);
    });
  });

  describe('POST /api/auth/otp/verify', () => {
    it('should verify valid OTP and return token', async () => {
      const otpResponse = await request(app)
        .post('/api/auth/otp/request')
        .send({
          phoneNumber: '+254712345679',
          tenantId: testTenant.id
        });

      const otpCode = '123456';

      const verifyResponse = await request(app)
        .post('/api/auth/otp/verify')
        .send({
          phoneNumber: '+254712345679',
          code: otpCode,
          tenantId: testTenant.id
        });

      expect(verifyResponse.status).toBe(200);
      expect(verifyResponse.body).toHaveProperty('token');
    });

    it('should return 401 for invalid OTP', async () => {
      const response = await request(app)
        .post('/api/auth/otp/verify')
        .send({
          phoneNumber: '+254712345678',
          code: '000000',
          tenantId: testTenant.id
        });

      expect(response.status).toBe(401);
    });

    it('should return 400 for expired OTP', async () => {
      await new Promise(resolve => setTimeout(resolve, 310000));

      const response = await request(app)
        .post('/api/auth/otp/verify')
        .send({
          phoneNumber: '+254712345678',
          code: '123456',
          tenantId: testTenant.id
        });

      expect(response.status).toBe(400);
      expect(response.body.error).toContain('expired');
    });
  });

  describe('POST /api/auth/google', () => {
    it('should authenticate with valid Google token', async () => {
      const response = await request(app)
        .post('/api/auth/google')
        .send({
          idToken: 'valid.google.id.token',
          tenantId: testTenant.id
        });

      expect(response.status).toBe(200);
      expect(response.body).toHaveProperty('token');
    });

    it('should create new user on first Google login', async () => {
      const response = await request(app)
        .post('/api/auth/google')
        .send({
          idToken: 'new.google.id.token',
          tenantId: testTenant.id
        });

      expect(response.status).toBe(200);
      expect(response.body.user).toHaveProperty('id');
    });
  });

  describe('POST /api/auth/refresh', () => {
    it('should refresh expired token', async () => {
      const loginResponse = await request(app)
        .post('/api/auth/login')
        .send({
          email: 'test@example.com',
          password: 'password123',
          tenantId: testTenant.id
        });

      const refreshResponse = await request(app)
        .post('/api/auth/refresh')
        .send({
          refreshToken: loginResponse.body.refreshToken
        });

      expect(refreshResponse.status).toBe(200);
      expect(refreshResponse.body).toHaveProperty('token');
    });

    it('should return 401 for invalid refresh token', async () => {
      const response = await request(app)
        .post('/api/auth/refresh')
        .send({
          refreshToken: 'invalid.token'
        });

      expect(response.status).toBe(401);
    });
  });
});
