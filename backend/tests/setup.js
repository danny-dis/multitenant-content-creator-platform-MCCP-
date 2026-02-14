const mongoose = require('mongoose');

beforeAll(async () => {
  const mongoUri = process.env.MONGO_URI || 'mongodb://localhost:27017/test-db';
  await mongoose.connect(mongoUri, {
    useNewUrlParser: true,
    useUnifiedTopology: true
  });
});

afterAll(async () => {
  await mongoose.connection.dropDatabase();
  await mongoose.connection.close();
});

afterEach(async () => {
  const collections = mongoose.connection.collections;
  for (const key in collections) {
    await collections[key].deleteMany({});
  }
});

global.mockAuth = {
  user: {
    id: 'test-user-id',
    email: 'test@example.com',
    tenantId: 'test-tenant-id',
    role: 'USER'
  },
  token: 'mock-jwt-token'
};

global.createMockRequest = (overrides = {}) => ({
  headers: {
    'authorization': `Bearer ${global.mockAuth.token}`,
    'x-tenant-id': 'test-tenant-id',
    ...overrides.headers
  },
  params: {},
  query: {},
  body: {},
  ...overrides
});

global.createMockResponse = () => {
  const res = {};
  res.status = jest.fn().mockReturnValue(res);
  res.json = jest.fn().mockReturnValue(res);
  res.send = jest.fn().mockReturnValue(res);
  return res;
};
