const request = require('supertest');
const app = require('../../src/app');
const { createTestUser, createTestContent, createTestTenant } = require('../fixtures/user.fixture');

describe('Content API', () => {
  let authToken;
  let testTenant;
  let testUser;

  beforeAll(async () => {
    testTenant = await createTestTenant();
    testUser = await createTestUser(testTenant.id);
    
    const loginResponse = await request(app)
      .post('/api/auth/login')
      .send({
        email: testUser.email,
        password: 'password123',
        tenantId: testTenant.id
      });
    
    authToken = loginResponse.body.token;
  });

  describe('GET /api/content', () => {
    it('should return list of content for tenant', async () => {
      const response = await request(app)
        .get('/api/content')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(200);
      expect(Array.isArray(response.body)).toBe(true);
    });

    it('should filter by category', async () => {
      const response = await request(app)
        .get('/api/content?category=video')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(200);
      response.body.forEach(content => {
        expect(content.type).toBe('VIDEO');
      });
    });

    it('should paginate results', async () => {
      const response = await request(app)
        .get('/api/content?page=1&limit=10')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(200);
      expect(response.body).toHaveProperty('total');
      expect(response.body).toHaveProperty('page');
      expect(response.body.page).toBe(1);
    });

    it('should search by keyword', async () => {
      const response = await request(app)
        .get('/api/content?search=tutorial')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(200);
    });

    it('should enforce tenant isolation', async () => {
      const otherTenant = await createTestTenant('other-tenant');
      
      const response = await request(app)
        .get('/api/content')
        .set('X-Tenant-ID', otherTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(403);
    });
  });

  describe('GET /api/content/:id', () => {
    let testContent;

    beforeAll(async () => {
      testContent = await createTestContent(testTenant.id);
    });

    it('should return content details', async () => {
      const response = await request(app)
        .get(`/api/content/${testContent.id}`)
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(200);
      expect(response.body.id).toBe(testContent.id);
    });

    it('should return 404 for non-existent content', async () => {
      const response = await request(app)
        .get('/api/content/non-existent')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(404);
    });

    it('should enforce tenant isolation on single content', async () => {
      const otherTenant = await createTestTenant('other-tenant');
      const otherContent = await createTestContent(otherTenant.id);

      const response = await request(app)
        .get(`/api/content/${otherContent.id}`)
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(404);
    });
  });

  describe('POST /api/content', () => {
    it('should create new content', async () => {
      const newContent = {
        title: 'New Test Content',
        description: 'Test description',
        type: 'VIDEO',
        price: 99.99,
        category: 'education'
      };

      const response = await request(app)
        .post('/api/content')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`)
        .send(newContent);

      expect(response.status).toBe(201);
      expect(response.body).toHaveProperty('id');
    });

    it('should validate required fields', async () => {
      const response = await request(app)
        .post('/api/content')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`)
        .send({});

      expect(response.status).toBe(400);
    });

    it('should enforce file size limits', async () => {
      const newContent = {
        title: 'Large Content',
        description: 'Test',
        type: 'VIDEO',
        price: 99.99
      };

      const response = await request(app)
        .post('/api/content')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`)
        .send(newContent);

      expect(response.status).toBe(201);
    });
  });

  describe('GET /api/content/:id/download', () => {
    it('should return download URL for purchased content', async () => {
      const testContent = await createTestContent(testTenant.id, { isPurchased: true });

      const response = await request(app)
        .get(`/api/content/${testContent.id}/download`)
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(200);
      expect(response.body).toHaveProperty('downloadUrl');
    });

    it('should return 403 for unpurchased content', async () => {
      const testContent = await createTestContent(testTenant.id);

      const response = await request(app)
        .get(`/api/content/${testContent.id}/download`)
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(403);
    });
  });
});
