const authService = require('../../src/services/auth.service');
const { createTestUser, createTestTenant } = require('../fixtures/user.fixture');

describe('Auth Service Unit Tests', () => {
  describe('validateEmail', () => {
    it('should return true for valid email', () => {
      const validEmails = [
        'test@example.com',
        'user.name@domain.co.ke',
        'user+tag@example.org'
      ];

      validEmails.forEach(email => {
        expect(authService.validateEmail(email)).toBe(true);
      });
    });

    it('should return false for invalid email', () => {
      const invalidEmails = [
        'invalid',
        '@example.com',
        'test@',
        'test@.com',
        ''
      ];

      invalidEmails.forEach(email => {
        expect(authService.validateEmail(email)).toBe(false);
      });
    });
  });

  describe('validatePhoneNumber', () => {
    it('should return true for valid MPesa numbers', () => {
      const validNumbers = [
        '+254712345678',
        '254712345678',
        '0712345678',
        '+254700000000'
      ];

      validNumbers.forEach(number => {
        expect(authService.validatePhoneNumber(number)).toBe(true);
      });
    });

    it('should return false for invalid numbers', () => {
      const invalidNumbers = [
        '+254512345678',
        '+1234567890',
        'invalid',
        ''
      ];

      invalidNumbers.forEach(number => {
        expect(authService.validatePhoneNumber(number)).toBe(false);
      });
    });
  });

  describe('generateOTP', () => {
    it('should generate 6-digit OTP', () => {
      const otp = authService.generateOTP();
      expect(otp).toMatch(/^\d{6}$/);
    });

    it('should generate unique OTPs', () => {
      const otps = new Set();
      for (let i = 0; i < 100; i++) {
        otps.add(authService.generateOTP());
      }
      expect(otps.size).toBe(100);
    });
  });

  describe('hashPassword', () => {
    it('should hash password consistently', async () => {
      const password = 'testPassword123';
      const hash1 = await authService.hashPassword(password);
      const hash2 = await authService.hashPassword(password);

      expect(hash1).not.toBe(password);
      expect(hash1).toBe(hash2);
    });

    it('should not hash empty passwords', async () => {
      await expect(authService.hashPassword('')).rejects.toThrow();
    });
  });

  describe('verifyPassword', () => {
    it('should verify correct password', async () => {
      const password = 'testPassword123';
      const hash = await authService.hashPassword(password);

      const result = await authService.verifyPassword(password, hash);
      expect(result).toBe(true);
    });

    it('should reject incorrect password', async () => {
      const hash = await authService.hashPassword('correctPassword');

      const result = await authService.verifyPassword('wrongPassword', hash);
      expect(result).toBe(false);
    });
  });

  describe('generateToken', () => {
    it('should generate valid JWT token', () => {
      const user = {
        id: 'user-123',
        email: 'test@example.com',
        tenantId: 'tenant-1'
      };

      const token = authService.generateToken(user);

      expect(token).toBeDefined();
      expect(typeof token).toBe('string');
      expect(token.split('.')).toHaveLength(3);
    });

    it('should include user payload in token', () => {
      const user = {
        id: 'user-123',
        email: 'test@example.com',
        tenantId: 'tenant-1'
      };

      const token = authService.generateToken(user);
      const payload = JSON.parse(Buffer.from(token.split('.')[1], 'base64').toString());

      expect(payload.userId).toBe(user.id);
      expect(payload.tenantId).toBe(user.tenantId);
    });
  });

  describe('verifyToken', () => {
    it('should verify valid token', () => {
      const user = {
        id: 'user-123',
        email: 'test@example.com',
        tenantId: 'tenant-1'
      };

      const token = authService.generateToken(user);
      const decoded = authService.verifyToken(token);

      expect(decoded.userId).toBe(user.id);
    });

    it('should throw on invalid token', () => {
      expect(() => {
        authService.verifyToken('invalid.token.here');
      }).toThrow();
    });

    it('should throw on expired token', () => {
      const user = {
        id: 'user-123',
        email: 'test@example.com',
        tenantId: 'tenant-1'
      };

      const token = authService.generateToken(user, { expiresIn: '-1s' });

      expect(() => {
        authService.verifyToken(token);
      }).toThrow();
    });
  });

  describe('rate limiting', () => {
    it('should track login attempts', async () => {
      const email = 'test@example.com';
      
      await authService.recordLoginAttempt(email);
      await authService.recordLoginAttempt(email);
      await authService.recordLoginAttempt(email);

      const attempts = authService.getLoginAttempts(email);
      expect(attempts.count).toBe(3);
    });

    it('should lock account after 5 failed attempts', async () => {
      const email = 'locktest@example.com';

      for (let i = 0; i < 5; i++) {
        await authService.recordLoginAttempt(email);
      }

      const isLocked = authService.isAccountLocked(email);
      expect(isLocked).toBe(true);
    });

    it('should reset attempts after successful login', async () => {
      const email = 'resettest@example.com';

      await authService.recordLoginAttempt(email);
      await authService.recordLoginAttempt(email);
      await authService.resetLoginAttempts(email);

      const attempts = authService.getLoginAttempts(email);
      expect(attempts.count).toBe(0);
    });
  });
});
