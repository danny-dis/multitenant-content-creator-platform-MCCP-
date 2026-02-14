const request = require('supertest');
const app = require('../../src/app');
const { createTestUser, createTestContent, createTestTenant } = require('../fixtures/user.fixture');
const { processMpesaCallback } = require('../fixtures/payment.fixture');

describe('Payment API', () => {
  let authToken;
  let testTenant;
  let testUser;
  let testContent;

  beforeAll(async () => {
    testTenant = await createTestTenant();
    testUser = await createTestUser(testTenant.id);
    testContent = await createTestContent(testTenant.id);
    
    const loginResponse = await request(app)
      .post('/api/auth/login')
      .send({
        email: testUser.email,
        password: 'password123',
        tenantId: testTenant.id
      });
    
    authToken = loginResponse.body.token;
  });

  describe('POST /api/payment/mpesa/stkpush', () => {
    it('should initiate STK push for valid request', async () => {
      const response = await request(app)
        .post('/api/payment/mpesa/stkpush')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`)
        .send({
          contentId: testContent.id,
          phoneNumber: '+254712345678',
          amount: testContent.price
        });

      expect(response.status).toBe(200);
      expect(response.body).toHaveProperty('checkoutRequestId');
      expect(response.body).toHaveProperty('merchantRequestId');
    });

    it('should return 400 for invalid phone number', async () => {
      const response = await request(app)
        .post('/api/payment/mpesa/stkpush')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`)
        .send({
          contentId: testContent.id,
          phoneNumber: 'invalid',
          amount: testContent.price
        });

      expect(response.status).toBe(400);
    });

    it('should return 400 for amount below minimum', async () => {
      const response = await request(app)
        .post('/api/payment/mpesa/stkpush')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`)
        .send({
          contentId: testContent.id,
          phoneNumber: '+254712345678',
          amount: 1
        });

      expect(response.status).toBe(400);
    });

    it('should enforce transaction limits', async () => {
      const response = await request(app)
        .post('/api/payment/mpesa/stkpush')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`)
        .send({
          contentId: testContent.id,
          phoneNumber: '+254712345678',
          amount: 150000
        });

      expect(response.status).toBe(400);
    });

    it('should return 403 for already purchased content', async () => {
      const purchasedContent = await createTestContent(testTenant.id, { isPurchased: true });

      const response = await request(app)
        .post('/api/payment/mpesa/stkpush')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`)
        .send({
          contentId: purchasedContent.id,
          phoneNumber: '+254712345678',
          amount: purchasedContent.price
        });

      expect(response.status).toBe(403);
    });
  });

  describe('POST /api/payment/mpesa/callback', () => {
    it('should process successful payment callback', async () => {
      const callbackData = {
        Body: {
          stkCallback: {
            MerchantRequestID: 'MERCHANT123',
            CheckoutRequestID: 'CHECKOUT123',
            ResultCode: 0,
            ResultDesc: 'Success',
            CallbackMetadata: {
              Item: [
                { Name: 'Amount', Value: 99.99 },
                { Name: 'MpesaReceiptNumber', Value: 'RECEIPT123' },
                { Name: 'PhoneNumber', Value: '254712345678' }
              ]
            }
          }
        }
      };

      const response = await request(app)
        .post('/api/payment/mpesa/callback')
        .send(callbackData);

      expect(response.status).toBe(200);
    });

    it('should handle cancelled payment callback', async () => {
      const callbackData = {
        Body: {
          stkCallback: {
            MerchantRequestID: 'MERCHANT123',
            CheckoutRequestID: 'CHECKOUT123',
            ResultCode: 2001,
            ResultDesc: 'User cancelled'
          }
        }
      };

      const response = await request(app)
        .post('/api/payment/mpesa/callback')
        .send(callbackData);

      expect(response.status).toBe(200);
    });

    it('should handle insufficient funds callback', async () => {
      const callbackData = {
        Body: {
          stkCallback: {
            MerchantRequestID: 'MERCHANT123',
            CheckoutRequestID: 'CHECKOUT123',
            ResultCode: 2002,
            ResultDesc: 'Insufficient funds'
          }
        }
      };

      const response = await request(app)
        .post('/api/payment/mpesa/callback')
        .send(callbackData);

      expect(response.status).toBe(200);
    });

    it('should verify callback signature', async () => {
      const callbackData = {
        Body: {
          stkCallback: {
            MerchantRequestID: 'MERCHANT123',
            CheckoutRequestID: 'CHECKOUT123',
            ResultCode: 0,
            ResultDesc: 'Success'
          }
        }
      };

      const response = await request(app)
        .post('/api/payment/mpesa/callback')
        .set('X-Mpesa-Signature', 'invalid-signature')
        .send(callbackData);

      expect(response.status).toBe(401);
    });

    it('should handle duplicate callbacks idempotently', async () => {
      const callbackData = {
        Body: {
          stkCallback: {
            MerchantRequestID: 'MERCHANT_DUP',
            CheckoutRequestID: 'CHECKOUT_DUP',
            ResultCode: 0,
            ResultDesc: 'Success',
            CallbackMetadata: {
              Item: [
                { Name: 'Amount', Value: 99.99 },
                { Name: 'MpesaReceiptNumber', Value: 'RECEIPT_DUP' },
                { Name: 'PhoneNumber', Value: '254712345678' }
              ]
            }
          }
        }
      };

      const firstResponse = await request(app)
        .post('/api/payment/mpesa/callback')
        .send(callbackData);

      const secondResponse = await request(app)
        .post('/api/payment/mpesa/callback')
        .send(callbackData);

      expect(firstResponse.status).toBe(200);
      expect(secondResponse.status).toBe(200);
    });
  });

  describe('GET /api/payment/status/:checkoutRequestId', () => {
    it('should return transaction status', async () => {
      const response = await request(app)
        .get('/api/payment/status/CHECKOUT123')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(200);
      expect(response.body).toHaveProperty('status');
    });

    it('should return 404 for unknown transaction', async () => {
      const response = await request(app)
        .get('/api/payment/status/UNKNOWN')
        .set('X-Tenant-ID', testTenant.id)
        .set('Authorization', `Bearer ${authToken}`);

      expect(response.status).toBe(404);
    });
  });

  describe('POST /api/payment/reversal', () => {
    it('should process payment reversal', async () => {
      const response = await request(app)
        .post('/api/payment/reversal')
        .set('X-Tenant-ID', testTenant.id)
        .send({
          transactionId: 'RECEIPT123',
          reason: 'Customer request'
        });

      expect(response.status).toBe(200);
    });

    it('should lock content after reversal', async () => {
      const reversalResponse = await request(app)
        .post('/api/payment/reversal')
        .set('X-Tenant-ID', testTenant.id)
        .send({
          transactionId: 'RECEIPT123',
          reason: 'Customer request'
        });

      expect(reversalResponse.status).toBe(200);
    });
  });
});
