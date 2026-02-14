const faker = require('faker');
const bcrypt = require('bcryptjs');

const testUsers = new Map();
const testTenants = new Map();
const testContent = new Map();

async function createTestUser(tenantId, overrides = {}) {
  const id = overrides.id || `user-${faker.random.uuid()}`;
  const email = overrides.email || faker.internet.email().toLowerCase();
  const password = overrides.password || 'password123';
  
  const hashedPassword = await bcrypt.hash(password, 10);
  
  const user = {
    id,
    email,
    password: hashedPassword,
    tenantId,
    displayName: faker.name.findName(),
    phoneNumber: overrides.phoneNumber || '+254712345678',
    role: overrides.role || 'USER',
    createdAt: new Date(),
    updatedAt: new Date(),
    ...overrides
  };
  
  testUsers.set(id, user);
  return user;
}

async function createTestAdmin(tenantId) {
  return createTestUser(tenantId, { role: 'ADMIN' });
}

function createTestTenant(id = null) {
  const tenantId = id || `tenant-${faker.random.uuid()}`;
  
  const tenant = {
    id: tenantId,
    name: faker.company.companyName(),
    subdomain: faker.internet.domainWord(),
    logoUrl: faker.image.imageUrl(),
    primaryColor: '#007AFF',
    secondaryColor: '#FFFFFF',
    config: {
      allowGoogleSignIn: true,
      allowOtpLogin: true,
      allowEmailLogin: true,
      enableOfflineMode: true,
      maxCacheSize: 100 * 1024 * 1024,
      supportedPaymentMethods: ['MPESA'],
      contentTypes: ['VIDEO', 'AUDIO', 'IMAGE'],
      maxUploadSize: 500 * 1024 * 1024
    },
    createdAt: new Date(),
    updatedAt: new Date()
  };
  
  testTenants.set(tenantId, tenant);
  return tenant;
}

function createTestContent(tenantId, overrides = {}) {
  const contentId = overrides.id || `content-${faker.random.uuid()}`;
  
  const content = {
    id: contentId,
    tenantId,
    title: overrides.title || faker.commerce.productName(),
    description: faker.lorem.paragraph(),
    type: overrides.type || 'VIDEO',
    price: overrides.price || parseFloat(faker.commerce.price()),
    creatorId: `creator-${faker.random.uuid()}`,
    creatorName: faker.name.findName(),
    thumbnailUrl: faker.image.imageUrl(),
    previewUrl: overrides.previewUrl || faker.image.videoUrl(),
    fileUrl: faker.image.videoUrl(),
    fileSize: faker.random.number({ min: 1024, max: 1024 * 1024 * 100 }),
    duration: faker.random.number({ min: 60, max: 3600 }),
    isPurchased: overrides.isPurchased || false,
    isDownloaded: false,
    category: faker.random.word(),
    tags: [faker.random.word(), faker.random.word()],
    createdAt: new Date(),
    updatedAt: new Date(),
    ...overrides
  };
  
  testContent.set(contentId, content);
  return content;
}

function createTestPurchase(userId, contentId, overrides = {}) {
  return {
    id: `purchase-${faker.random.uuid()}`,
    userId,
    contentId,
    amount: overrides.amount || 99.99,
    currency: 'KES',
    paymentMethod: 'MPESA',
    status: overrides.status || 'COMPLETED',
    transactionId: `TXN${Date.now()}`,
    mpesaReceiptNumber: `RECEIPT${Date.now()}`,
    createdAt: new Date(),
    ...overrides
  };
}

function getTestUser(id) {
  return testUsers.get(id);
}

function getTestTenant(id) {
  return testTenants.get(id);
}

function getTestContent(id) {
  return testContent.get(id);
}

function clearTestData() {
  testUsers.clear();
  testTenants.clear();
  testContent.clear();
}

function createTestJwtPayload(user, tenantId) {
  return {
    userId: user.id,
    email: user.email,
    tenantId: tenantId || user.tenantId,
    role: user.role,
    iat: Math.floor(Date.now() / 1000),
    exp: Math.floor(Date.now() / 1000) + 3600
  };
}

module.exports = {
  createTestUser,
  createTestAdmin,
  createTestTenant,
  createTestContent,
  createTestPurchase,
  getTestUser,
  getTestTenant,
  getTestContent,
  clearTestData,
  createTestJwtPayload
};
