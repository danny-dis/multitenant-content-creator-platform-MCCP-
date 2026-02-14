const faker = require('faker');

function createSuccessfulCallback(overrides = {}) {
  return {
    Body: {
      stkCallback: {
        MerchantRequestID: overrides.merchantRequestId || `MERCHANT${Date.now()}`,
        CheckoutRequestID: overrides.checkoutRequestId || `CHECKOUT${Date.now()}`,
        ResultCode: 0,
        ResultDesc: 'Success',
        CallbackMetadata: {
          Item: [
            { Name: 'Amount', Value: overrides.amount || 99.99 },
            { Name: 'MpesaReceiptNumber', Value: overrides.receiptNumber || `RECEIPT${Date.now()}` },
            { Name: 'PhoneNumber', Value: overrides.phoneNumber || '254712345678' },
            { Name: 'TransactionDate', Value: parseInt(faker.date.recent().toISOString().replace(/\D/g, '').slice(0, 14)) },
            { Name: 'AccountReference', Value: overrides.accountReference || 'CONTENT123' }
          ]
        }
      }
    }
  };
}

function createCancelledCallback(overrides = {}) {
  return {
    Body: {
      stkCallback: {
        MerchantRequestID: overrides.merchantRequestId || `MERCHANT${Date.now()}`,
        CheckoutRequestID: overrides.checkoutRequestId || `CHECKOUT${Date.now()}`,
        ResultCode: 2001,
        ResultDesc: 'The balance is insufficient for the transaction',
        CallbackMetadata: {
          Item: []
        }
      }
    }
  };
}

function createInsufficientFundsCallback(overrides = {}) {
  return {
    Body: {
      stkCallback: {
        MerchantRequestID: overrides.merchantRequestId || `MERCHANT${Date.now()}`,
        CheckoutRequestID: overrides.checkoutRequestId || `CHECKOUT${Date.now()}`,
        ResultCode: 2001,
        ResultDesc: 'The balance is insufficient for the transaction',
        CallbackMetadata: {
          Item: []
        }
      }
    }
  };
}

function createTimeoutCallback(overrides = {}) {
  return {
    Body: {
      stkCallback: {
        MerchantRequestID: overrides.merchantRequestId || `MERCHANT${Date.now()}`,
        CheckoutRequestID: overrides.checkoutRequestId || `CHECKOUT${Date.now()}`,
        ResultCode: 2003,
        ResultDesc: 'Request cancelled by user',
        CallbackMetadata: {
          Item: []
        }
      }
    }
  };
}

function createInvalidCallback(overrides = {}) {
  return {
    Body: {
      stkCallback: {
        MerchantRequestID: overrides.merchantRequestId || `MERCHANT${Date.now()}`,
        CheckoutRequestID: overrides.checkoutRequestId || `CHECKOUT${Date.now()}`,
        ResultCode: 1001,
        ResultDesc: 'The endpoint is not configured',
        CallbackMetadata: {
          Item: []
        }
      }
    }
  };
}

function createMpesaRequest(overrides = {}) {
  return {
    phoneNumber: overrides.phoneNumber || '+254712345678',
    amount: overrides.amount || 99.99,
    contentId: overrides.contentId || 'content-123',
    tenantId: overrides.tenantId || 'tenant-1',
    accountReference: overrides.accountReference || 'CONTENT123',
    transactionType: overrides.transactionType || 'CustomerBuyGoodsOnline'
  };
}

function createStkPushResponse(overrides = {}) {
  return {
    checkoutRequestId: overrides.checkoutRequestId || `CHECKOUT${Date.now()}`,
    merchantRequestId: overrides.merchantRequestId || `MERCHANT${Date.now()}`,
    responseCode: '0',
    responseDescription: 'Success',
    customerMessage: 'Success. Request accepted for processing'
  };
}

function createTransactionStatus(overrides = {}) {
  return {
    transactionId: overrides.transactionId || `TXN${Date.now()}`,
    checkoutRequestId: overrides.checkoutRequestId || `CHECKOUT${Date.now()}`,
    amount: overrides.amount || 99.99,
    status: overrides.status || 'COMPLETED',
    receiptNumber: overrides.receiptNumber || `RECEIPT${Date.now()}`,
    phoneNumber: overrides.phoneNumber || '+254712345678',
    transactionDate: overrides.transactionDate || new Date().toISOString(),
    description: overrides.description || 'Success'
  };
}

async function processMpesaCallback(callback) {
  const { processCallback } = require('../../src/services/payment.service');
  return processCallback(callback.Body.stkCallback);
}

module.exports = {
  createSuccessfulCallback,
  createCancelledCallback,
  createInsufficientFundsCallback,
  createTimeoutCallback,
  createInvalidCallback,
  createMpesaRequest,
  createStkPushResponse,
  createTransactionStatus,
  processMpesaCallback
};
