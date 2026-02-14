const request = require('supertest');
const app = require('../../src/app');
const { createTestUser, createTestTenant, createTestContent } = require('../fixtures/user.fixture');

describe('Multi-Tenant Isolation Tests', () => {
  let tenant1;
  let tenant2;
  let user1;
  let user2;
  let token1;
  let token2;

  beforeAll(async () => {
    tenant1 = await createTestTenant('tenant-1');
    tenant2 = await createTestTenant('tenant-2');
    
    user1 = await createTestUser(tenant1.id);
    user2 = await createTestUser(tenant2.id);

    const login1 = await request(app)
      .post('/api/auth/login')
      .send({ email: user1.email, password: 'password123', tenantId: tenant1.id });
    token1 = login1.body.token;

    const login2 = await request(app)
      .post('/api/auth/login')
      .send({ email: user2.email, password: 'password123', tenantId: tenant2.id });
    token2 = login2.body.token;
  });

  describe('Data Isolation', () => {
    it('should not allow tenant-1 user to access tenant-2 content', async () => {
      const content2 = await createTestContent(tenant2.id);

      const response = await request(app)
        .get(`/api/content/${content2.id}`)
        .set('X-Tenant-ID', tenant1.id)
        .set('Authorization', `Bearer ${token1}`);

      expect(response.status).toBe(404);
    });

    it('should not allow tenant-2 user to access tenant-1 content', async () => {
      const content1 = await createTestContent(tenant1.id);

      const response = await request(app)
        .get(`/api/content/${content1.id}`)
        .set('X-Tenant-ID', tenant2.id)
        .set('Authorization', `Bearer ${token2}`);

      expect(response.status).toBe(404);
    });

    it('should filter content list by tenant', async () => {
      await createTestContent(tenant1.id);
      await createTestContent(tenant2.id);

      const response1 = await request(app)
        .get('/api/content')
        .set('X-Tenant-ID', tenant1.id)
        .set('Authorization', `Bearer ${token1}`);

      const response2 = await request(app)
        .get('/api/content')
        .set('X-Tenant-ID', tenant2.id)
        .set('Authorization', `Bearer ${token2}`);

      response1.body.forEach(content => {
        expect(content.tenantId).toBe(tenant1.id);
      });

      response2.body.forEach(content => {
        expect(content.tenantId).toBe(tenant2.id);
      });
    });

    it('should not allow cross-tenant purchase', async () => {
      const content2 = await createTestContent(tenant2.id);

      const response = await request(app)
        .post('/api/payment/mpesa/stkpush')
        .set('X-Tenant-ID', tenant1.id)
        .set('Authorization', `Bearer ${token1}`)
        .send({
          contentId: content2.id,
          phoneNumber: '+254712345678',
          amount: 99.99
        });

      expect(response.status).toBe(404);
    });
  });

  describe('Tenant Header Manipulation', () => {
    it('should not allow changing tenant ID in header', async () => {
      const response = await request(app)
        .get('/api/content')
        .set('X-Tenant-ID', tenant2.id)
        .set('Authorization', `Bearer ${token1}`);

      expect(response.status).toBe(403);
    });

    it('should extract tenant from token', async () => {
      const response = await request(app)
        .get('/api/user/me')
        .set('Authorization', `Bearer ${token1}`);

      expect(response.status).toBe(200);
      expect(response.body.tenantId).toBe(tenant1.id);
    });
  });

  describe('Cache Isolation', () => {
    it('should not leak tenant data in cache', async () => {
      const content1 = await createTestContent(tenant1.id, { title: 'Tenant 1 Secret' });
      const content2 = await createTestContent(tenant2.id, { title: 'Tenant 2 Secret' });

      await request(app)
        .get(`/api/content/${content1.id}`)
        .set('X-Tenant-ID', tenant1.id)
        .set('Authorization', `Bearer ${token1}`);

      const response = await request(app)
        .get(`/api/content/${content1.id}`)
        .set('X-Tenant-ID', tenant1.id)
        .set('Authorization', `Bearer ${token1}`);

      expect(response.body.title).toBe('Tenant 1 Secret');
      expect(response.body).not.toHaveProperty('Tenant 2 Secret');
    });

    it('should clear cache on tenant switch', async () => {
      const content1 = await createTestContent(tenant1.id);
      const content2 = await createTestContent(tenant2.id);

      await request(app)
        .get(`/api/content/${content1.id}`)
        .set('X-Tenant-ID', tenant1.id)
        .set('Authorization', `Bearer ${token1}`);

      const response = await request(app)
        .get('/api/switch-tenant')
        .set('Authorization', `Bearer ${token1}`)
        .send({ targetTenantId: tenant2.id });

      expect(response.status).toBe(200);
    });
  });

  describe('Branding Isolation', () => {
    it('should load tenant-specific branding', async () => {
      const response = await request(app)
        .get('/api/tenant/config')
        .set('X-Tenant-ID', tenant1.id);

      expect(response.status).toBe(200);
      expect(response.body.config).toHaveProperty('primaryColor');
    });

    it('should not expose other tenant configs', async () => {
      const response = await request(app)
        .get('/api/tenant/config')
        .set('X-Tenant-ID', tenant1.id);

      expect(response.body.config).not.toHaveProperty('tenant-2');
    });
  });

  describe('Payment Isolation', () => {
    it('should not allow payment to wrong tenant', async () => {
      const content2 = await createTestContent(tenant2.id);

      const response = await request(app)
        .post('/api/payment/mpesa/stkpush')
        .set('X-Tenant-ID', tenant1.id)
        .set('Authorization', `Bearer ${token1}`)
        .send({
          contentId: content2.id,
          phoneNumber: '+254712345678',
          amount: 99.99
        });

      expect(response.status).toBe(404);
    });

    it('should correctly attribute payment to tenant', async () => {
      const content1 = await createTestContent(tenant1.id);

      const response = await request(app)
        .post('/api/payment/mpesa/stkpush')
        .set('X-Tenant-ID', tenant1.id)
        .set('Authorization', `Bearer ${token1}`)
        .send({
          contentId: content1.id,
          phoneNumber: '+254712345678',
          amount: 99.99
        });

      expect(response.body).toHaveProperty('checkoutRequestId');
    });
  });

  describe('Admin Isolation', () => {
    it('tenant admin should only see their tenant users', async () => {
      const admin1 = await createTestUser(tenant1.id, { role: 'ADMIN' });
      
      const adminLogin = await request(app)
        .post('/api/auth/login')
        .send({ email: admin1.email, password: 'password123', tenantId: tenant1.id });

      const response = await request(app)
        .get('/api/admin/users')
        .set('X-Tenant-ID', tenant1.id)
        .set('Authorization', `Bearer ${adminLogin.body.token}`);

      response.body.forEach(user => {
        expect(user.tenantId).toBe(tenant1.id);
      });
    });
  });
});
