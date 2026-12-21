import type { RuntimeBindings } from '../../types.js';
import { runtimeValue } from '../../types.js';

export const MAX_PRODUCT_IMAGE_BYTES = 5 * 1024 * 1024;

export type AllowedImageType = 'image/jpeg' | 'image/png' | 'image/webp';

export type NeonStorageConfig = {
  endpoint: string;
  accessKeyId: string;
  secretAccessKey: string;
  region: string;
  bucket: string;
  publicBaseUrl: string;
};

export function neonStorageConfig(
  bindings: RuntimeBindings | undefined,
): NeonStorageConfig | null {
  const endpoint = runtimeValue(bindings, 'AWS_ENDPOINT_URL_S3')?.trim().replace(/\/+$/, '');
  const accessKeyId = runtimeValue(bindings, 'AWS_ACCESS_KEY_ID')?.trim();
  const secretAccessKey = runtimeValue(bindings, 'AWS_SECRET_ACCESS_KEY')?.trim();
  const region = runtimeValue(bindings, 'AWS_REGION')?.trim();
  const bucket = runtimeValue(bindings, 'NEON_STORAGE_BUCKET')?.trim();
  if (!endpoint || !accessKeyId || !secretAccessKey || !region || !bucket) {
    return null;
  }
  const publicBaseOverride = runtimeValue(bindings, 'NEON_STORAGE_PUBLIC_BASE_URL')
    ?.trim()
    .replace(/\/+$/, '');
  return {
    endpoint,
    accessKeyId,
    secretAccessKey,
    region,
    bucket,
    publicBaseUrl: publicBaseOverride || `${endpoint}/${encodePathSegment(bucket)}`,
  };
}

export function normalizeImageContentType(raw: string | undefined): AllowedImageType | null {
  if (!raw) return null;
  const mediaType = raw.split(';', 1)[0]?.trim().toLowerCase();
  if (mediaType === 'image/jpeg' || mediaType === 'image/jpg') return 'image/jpeg';
  if (mediaType === 'image/png') return 'image/png';
  if (mediaType === 'image/webp') return 'image/webp';
  return null;
}

export function imageExtensionForType(contentType: AllowedImageType): 'jpg' | 'png' | 'webp' {
  switch (contentType) {
    case 'image/jpeg':
      return 'jpg';
    case 'image/png':
      return 'png';
    case 'image/webp':
      return 'webp';
  }
}

export function matchesImageMagicBytes(
  bytes: Uint8Array,
  expected: AllowedImageType,
): boolean {
  if (expected === 'image/jpeg') {
    return bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff;
  }
  if (expected === 'image/png') {
    return (
      bytes.length >= 8 &&
      bytes[0] === 0x89 &&
      bytes[1] === 0x50 &&
      bytes[2] === 0x4e &&
      bytes[3] === 0x47 &&
      bytes[4] === 0x0d &&
      bytes[5] === 0x0a &&
      bytes[6] === 0x1a &&
      bytes[7] === 0x0a
    );
  }
  // WebP container: "RIFF" <4-byte size> "WEBP"
  return (
    bytes.length >= 12 &&
    bytes[0] === 0x52 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x46 &&
    bytes[8] === 0x57 &&
    bytes[9] === 0x45 &&
    bytes[10] === 0x42 &&
    bytes[11] === 0x50
  );
}

export function buildProductImageObjectKey(
  supplierId: string,
  contentType: AllowedImageType,
  id: string = crypto.randomUUID(),
): string {
  const safeSupplier = supplierId.replace(/[^a-zA-Z0-9_-]/g, '_').slice(0, 64) || 'supplier';
  const safeId = id.replace(/[^a-zA-Z0-9-]/g, '');
  return `products/${safeSupplier}/${safeId}.${imageExtensionForType(contentType)}`;
}

function encodePathSegment(segment: string): string {
  return encodeURIComponent(segment).replace(/[!'()*]/g, (ch) =>
    `%${ch.charCodeAt(0).toString(16).toUpperCase()}`,
  );
}

function toHex(buffer: ArrayBuffer): string {
  const view = new Uint8Array(buffer);
  let out = '';
  for (let i = 0; i < view.length; i++) {
    out += view[i]!.toString(16).padStart(2, '0');
  }
  return out;
}

const encoder = new TextEncoder();

async function sha256Hex(data: BufferSource): Promise<string> {
  return toHex(await crypto.subtle.digest('SHA-256', data));
}

async function hmacSha256(key: BufferSource, message: string): Promise<ArrayBuffer> {
  const cryptoKey = await crypto.subtle.importKey(
    'raw',
    key,
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  return crypto.subtle.sign('HMAC', cryptoKey, encoder.encode(message));
}

function amzDateString(now: Date): { amzDate: string; dateStamp: string } {
  const iso = now.toISOString().replace(/[:-]|\.\d{3}/g, '');
  return {
    amzDate: iso,
    dateStamp: iso.slice(0, 8),
  };
}

export async function signS3PutRequest(input: {
  config: NeonStorageConfig;
  objectKey: string;
  contentType: AllowedImageType;
  bytes: Uint8Array;
  now?: Date;
}): Promise<{ url: string; headers: Record<string, string> }> {
  const { config, objectKey, contentType, bytes } = input;
  const now = input.now ?? new Date();
  const { amzDate, dateStamp } = amzDateString(now);

  const encodedBucket = encodePathSegment(config.bucket);
  const encodedKey = objectKey.split('/').map(encodePathSegment).join('/');
  const endpointUrl = new URL(config.endpoint);
  const basePath = endpointUrl.pathname.replace(/\/+$/, '');
  const canonicalUri = `${basePath}/${encodedBucket}/${encodedKey}`;
  const url = `${endpointUrl.origin}${canonicalUri}`;
  const host = endpointUrl.host;

  const payloadHash = await sha256Hex(bytes as unknown as BufferSource);
  const canonicalHeaders =
    `content-type:${contentType}\n` +
    `host:${host}\n` +
    `x-amz-content-sha256:${payloadHash}\n` +
    `x-amz-date:${amzDate}\n`;
  const signedHeaders = 'content-type;host;x-amz-content-sha256;x-amz-date';

  const canonicalRequest = [
    'PUT',
    canonicalUri,
    '',
    canonicalHeaders,
    signedHeaders,
    payloadHash,
  ].join('\n');

  const credentialScope = `${dateStamp}/${config.region}/s3/aws4_request`;
  const stringToSign = [
    'AWS4-HMAC-SHA256',
    amzDate,
    credentialScope,
    await sha256Hex(encoder.encode(canonicalRequest)),
  ].join('\n');

  const kDate = await hmacSha256(encoder.encode(`AWS4${config.secretAccessKey}`), dateStamp);
  const kRegion = await hmacSha256(kDate, config.region);
  const kService = await hmacSha256(kRegion, 's3');
  const kSigning = await hmacSha256(kService, 'aws4_request');
  const signature = toHex(await hmacSha256(kSigning, stringToSign));

  const authorization =
    `AWS4-HMAC-SHA256 Credential=${config.accessKeyId}/${credentialScope}, ` +
    `SignedHeaders=${signedHeaders}, Signature=${signature}`;

  return {
    url,
    headers: {
      'Content-Type': contentType,
      'x-amz-content-sha256': payloadHash,
      'x-amz-date': amzDate,
      Authorization: authorization,
      'Cache-Control': 'public, max-age=31536000, immutable',
    },
  };
}

export async function uploadProductImageToNeon(input: {
  config: NeonStorageConfig;
  supplierId: string;
  contentType: AllowedImageType;
  bytes: Uint8Array;
  fetchImpl?: typeof fetch;
}): Promise<{ objectKey: string; imageUrl: string }> {
  const objectKey = buildProductImageObjectKey(input.supplierId, input.contentType);
  const signed = await signS3PutRequest({
    config: input.config,
    objectKey,
    contentType: input.contentType,
    bytes: input.bytes,
  });

  const doFetch = input.fetchImpl ?? fetch;
  const response = await doFetch(signed.url, {
    method: 'PUT',
    headers: signed.headers,
    body: input.bytes as unknown as BodyInit,
  });
  if (!response.ok) {
    throw new Error(`Object storage upload failed with status ${response.status}`);
  }

  const encodedKey = objectKey.split('/').map(encodePathSegment).join('/');
  return {
    objectKey,
    imageUrl: `${input.config.publicBaseUrl}/${encodedKey}`,
  };
}
