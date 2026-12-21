import assert from 'node:assert/strict';
import test from 'node:test';
import {
  buildProductImageObjectKey,
  matchesImageMagicBytes,
  normalizeImageContentType,
  signS3PutRequest,
  uploadProductImageToNeon,
  type NeonStorageConfig,
} from '../src/modules/supplier/object_storage.js';

const testConfig: NeonStorageConfig = {
  endpoint: 'https://br-demo.storage.c-2.us-east-2.aws.neon.tech',
  accessKeyId: 'nak_test_example',
  secretAccessKey: 'secret_test_example',
  region: 'us-east-2',
  bucket: 'campuskart-products',
  publicBaseUrl:
    'https://br-demo.storage.c-2.us-east-2.aws.neon.tech/campuskart-products',
};

const jpegBytes = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);
const pngBytes = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00]);
const webpBytes = new Uint8Array([
  0x52, 0x49, 0x46, 0x46, 0x24, 0x00, 0x00, 0x00, 0x57, 0x45, 0x42, 0x50,
]);

test('validates allowed image MIME types and magic bytes', () => {
  assert.equal(normalizeImageContentType('image/jpeg; charset=utf-8'), 'image/jpeg');
  assert.equal(normalizeImageContentType('image/png'), 'image/png');
  assert.equal(normalizeImageContentType('image/webp'), 'image/webp');
  assert.equal(normalizeImageContentType('image/svg+xml'), null);
  assert.equal(normalizeImageContentType('text/plain'), null);

  assert.equal(matchesImageMagicBytes(jpegBytes, 'image/jpeg'), true);
  assert.equal(matchesImageMagicBytes(pngBytes, 'image/png'), true);
  assert.equal(matchesImageMagicBytes(webpBytes, 'image/webp'), true);
  assert.equal(matchesImageMagicBytes(new TextEncoder().encode('<svg/>'), 'image/png'), false);
  assert.equal(matchesImageMagicBytes(jpegBytes, 'image/png'), false);
});

test('builds safe supplier-scoped object keys', () => {
  const key = buildProductImageObjectKey('../supplier A/1', 'image/webp', 'abc-123');
  assert.equal(key, 'products/___supplier_A_1/abc-123.webp');
});

test('signs path-style AWS SigV4 PUT requests for Neon Object Storage', async () => {
  const signed = await signS3PutRequest({
    config: testConfig,
    objectKey: 'products/sup-1/img-1.png',
    contentType: 'image/png',
    bytes: pngBytes,
    now: new Date('2026-12-21T08:00:00.000Z'),
  });

  assert.equal(
    signed.url,
    'https://br-demo.storage.c-2.us-east-2.aws.neon.tech/campuskart-products/products/sup-1/img-1.png',
  );
  assert.equal(signed.headers['Content-Type'], 'image/png');
  assert.equal(signed.headers['x-amz-date'], '20261221T080000Z');
  assert.match(
    signed.headers.Authorization!,
    /^AWS4-HMAC-SHA256 Credential=nak_test_example\/20261221\/us-east-2\/s3\/aws4_request, SignedHeaders=content-type;host;x-amz-content-sha256;x-amz-date, Signature=[0-9a-f]{64}$/,
  );
});

test('uploads image bytes via mocked fetch and returns public image URL', async () => {
  let seenMethod: string | undefined;
  let seenUrl: string | undefined;
  let seenContentType: string | undefined;

  const result = await uploadProductImageToNeon({
    config: testConfig,
    supplierId: 'sup-demo',
    contentType: 'image/jpeg',
    bytes: jpegBytes,
    fetchImpl: (async (url, init) => {
      seenUrl = String(url);
      seenMethod = init?.method;
      seenContentType = (init?.headers as Record<string, string>)['Content-Type'];
      return new Response('', { status: 200 });
    }) as typeof fetch,
  });

  assert.equal(seenMethod, 'PUT');
  assert.equal(seenContentType, 'image/jpeg');
  assert.ok(seenUrl?.startsWith(`${testConfig.publicBaseUrl}/products/sup-demo/`));
  assert.equal(result.imageUrl, `${testConfig.publicBaseUrl}/${result.objectKey}`);
  assert.ok(result.objectKey.endsWith('.jpg'));
});

test('throws when object storage responds with an error status', async () => {
  await assert.rejects(
    () =>
      uploadProductImageToNeon({
        config: testConfig,
        supplierId: 'sup-demo',
        contentType: 'image/png',
        bytes: pngBytes,
        fetchImpl: (async () => new Response('denied', { status: 403 })) as typeof fetch,
      }),
    /status 403/,
  );
});
