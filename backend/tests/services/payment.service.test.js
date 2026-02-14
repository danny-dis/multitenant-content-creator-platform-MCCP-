const paymentService = require('../../src/services/payment.service');

describe('Payment Service Unit Tests', () => {
  describe('validateAmount', () => {
    it('should validate correct amount', () => {
      expect(paymentService.validateAmount(100)).toBe(true);
      expect(paymentService.validateAmount(99.99)).toBe(true);
      expect(paymentService.validateAmount(1)).toBe(true);
    });

    it('should reject invalid amounts', () => {
      expect(paymentService.validateAmount(0)).toBe(false);
      expect(paymentService.validateAmount(-1)).toBe(false);
      expect(paymentService.validateAmount(NaN)).toBe(false);
    });

    it('should enforce minimum amount', () => {
      expect(paymentService.validateAmount(10)).toBe(false);
      expect(paymentService.validateAmount(10.01)).toBe(true);
    });

    it('should enforce maximum amount', () => {
      expect(paymentService.validateAmount(150000)).toBe(false);
      expect(paymentService.validateAmount(149999)).toBe(true);
    });
  });

  describe('validatePhoneNumber', () => {
    it('should validate MPesa phone numbers', () => {
      expect(paymentService.validatePhoneNumber('+254712345678')).toBe(true);
      expect(paymentService.validatePhoneNumber('0712345678')).toBe(true);
      expect(paymentService.validatePhoneNumber('254712345678')).toBe(true);
    });

    it('should reject non-MPesa numbers', () => {
      expect(paymentService.validatePhoneNumber('+1234567890')).toBe(false);
      expect(paymentService.validatePhoneNumber('+254812345678')).toBe(false);
    });
  });

  describe('calculateTransactionFee', () => {
    it('should calculate correct fee for amounts under 100', () => {
      const fee = paymentService.calculateTransactionFee(50);
      expect(fee).toBe(0);
    });

    it('should calculate correct fee for amounts 100-1000', () => {
      const fee = paymentService.calculateTransactionFee(500);
      expect(fee).toBeGreaterThan(0);
    });

    it('should calculate correct fee for amounts over 1000', () => {
      const fee = paymentService.calculateTransactionFee(5000);
      expect(fee).toBeGreaterThan(0);
    });
  });

  describe('initiateSTKPush', () => {
    it('should initiate STK push with valid parameters', async () => {
      const result = await paymentService.initiateSTKPush({
        phoneNumber: '+254712345678',
        amount: 100,
        contentId: 'content-123',
        tenantId: 'tenant-1'
      });

      expect(result).toHaveProperty('checkoutRequestId');
      expect(result).toHaveProperty('merchantRequestId');
    });

    it('should fail with invalid phone number', async () => {
      await expect(paymentService.initiateSTKPush({
        phoneNumber: 'invalid',
        amount: 100,
        contentId: 'content-123',
        tenantId: 'tenant-1'
      })).rejects.toThrow();
    });
  });

  describe('processCallback', () => {
    it('should process successful callback', async () => {
      const callback = {
        ResultCode: 0,
        ResultDesc: 'Success',
        CallbackMetadata: {
          Item: [
            { Name: 'Amount', Value: 100 },
            { Name: 'MpesaReceiptNumber', Value: 'RECEIPT123' },
            { Name: 'PhoneNumber', Value: '254712345678' }
          ]
        }
      };

      const result = await paymentService.processCallback(callback);
      expect(result.status).toBe('SUCCESS');
    });

    it('should handle cancelled callback', async () => {
      const callback = {
        ResultCode: 2001,
        ResultDesc: 'User cancelled'
      };

      const result = await paymentService.processCallback(callback);
      expect(result.status).toBe('CANCELLED');
    });

    it('should handle insufficient funds callback', async () => {
      const callback = {
        ResultCode: 2002,
        ResultDesc: 'Insufficient funds'
      };

      const result = await paymentService.processCallback(callback);
      expect(result.status).toBe('INSUFFICIENT_FUNDS');
    });

    it('should handle timeout callback', async () => {
      const callback = {
        ResultCode: 2003,
        ResultDesc: 'Request timeout'
      };

      const result = await paymentService.processCallback(callback);
      expect(result.status).toBe('TIMEOUT');
    });
  });

  describe('verifyCallbackSignature', () => {
    it('should verify valid signature', () => {
      const payload = JSON.stringify({ test: 'data' });
      const signature = paymentService.generateSignature(payload);

      expect(paymentService.verifyCallbackSignature(payload, signature)).toBe(true);
    });

    it('should reject invalid signature', () => {
      const payload = JSON.stringify({ test: 'data' });
      
      expect(paymentService.verifyCallbackSignature(payload, 'invalid')).toBe(false);
    });

    it('should reject tampered payload', () => {
      const payload = JSON.stringify({ test: 'data' });
      const signature = paymentService.generateSignature(payload);
      const tamperedPayload = JSON.stringify({ test: 'modified' });

      expect(paymentService.verifyCallbackSignature(tamperedPayload, signature)).toBe(false);
    });
  });

  describe('idempotency', () => {
    it('should detect duplicate transactions', async () => {
      const transactionId = 'TXN123';
      
      await paymentService.recordTransaction(transactionId);
      
      const isDuplicate = await paymentService.isDuplicateTransaction(transactionId);
      expect(isDuplicate).toBe(true);
    });

    it('should allow unique transactions', async () => {
      const transactionId = 'TXN_UNIQUE_' + Date.now();
      
      const isDuplicate = await paymentService.isDuplicateTransaction(transactionId);
      expect(isDuplicate).toBe(false);
    });
  });

  describe('transaction limits', () => {
    it('should check daily limit', async () => {
      const userId = 'user-123';
      
      for (let i = 0; i < 10; i++) {
        await paymentService.recordTransaction(`TXN${i}`, userId);
      }

      const canTransact = await paymentService.checkDailyLimit(userId);
      expect(canTransact).toBe(false);
    });

    it('should reset daily limit', async () => {
      const userId = 'user-reset';
      
      await paymentService.resetDailyLimit(userId);
      const canTransact = await paymentService.checkDailyLimit(userId);
      expect(canTransact).toBe(true);
    });
  });
});
