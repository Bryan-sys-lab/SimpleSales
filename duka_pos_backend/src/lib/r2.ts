/**
 * Cloudflare R2 storage service for profile images and encrypted backups.
 *
 * Images are stored in Cloudflare R2 (S3-compatible object storage).
 * Profile photos and opaque encrypted workspace backups are stored in R2.
 * Other images (receipts and product images) stay on the user's device.
 *
 * Environment variables:
 *   R2_ENDPOINT        - R2 endpoint URL (e.g. https://<account>.r2.cloudflarestorage.com)
 *   R2_ACCESS_KEY_ID   - R2 access key
 *   R2_SECRET_ACCESS_KEY - R2 secret key
 *   R2_BUCKET_NAME     - R2 bucket name
 *   R2_PUBLIC_URL      - Public URL for accessing objects (e.g. https://pub-<id>.r2.dev)
 */
import { S3Client, PutObjectCommand, GetObjectCommand, DeleteObjectCommand, HeadObjectCommand } from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';

const r2 = new S3Client({
  endpoint: process.env.R2_ENDPOINT,
  region: 'auto',
  credentials: {
    accessKeyId: process.env.R2_ACCESS_KEY_ID || '',
    secretAccessKey: process.env.R2_SECRET_ACCESS_KEY || '',
  },
  forcePathStyle: true,
});

const BUCKET = process.env.R2_BUCKET_NAME || 'duka-pos-profile-photos';

export type BackupStorage = Pick<R2Bucket, 'put' | 'get' | 'delete'>;
export type ProfileImageStorage = Pick<R2Bucket, 'head' | 'delete'>;
export type ProfilePhotoMetadata = {
  size: number | null;
  contentType: string | null;
};

function isR2NotFound(error: unknown): boolean {
  if (!error || typeof error !== 'object') return false;
  const candidate = error as {
    name?: unknown;
    $metadata?: { httpStatusCode?: unknown };
  };
  return candidate.name === 'NotFound' || candidate.$metadata?.httpStatusCode === 404;
}

export function isR2Configured(backupStorage?: BackupStorage): boolean {
  return Boolean(
    backupStorage ||
    process.env.R2_ENDPOINT?.trim() &&
    process.env.R2_ACCESS_KEY_ID?.trim() &&
    process.env.R2_SECRET_ACCESS_KEY?.trim() &&
    process.env.R2_BUCKET_NAME?.trim(),
  );
}

/**
 * Upload a profile photo to R2.
 * Returns the object key and public URL.
 */
export async function uploadProfilePhoto(params: {
  userId: string;
  fileName: string;
  contentType: string;
  body: Buffer | Uint8Array;
}) {
  const key = `profile-photos/${params.userId}/${params.fileName}`;

  await r2.send(new PutObjectCommand({
    Bucket: BUCKET,
    Key: key,
    Body: params.body,
    ContentType: params.contentType,
  }));

  const publicUrl = `${process.env.R2_PUBLIC_URL || ''}/${key}`;

  return {
    key,
    publicUrl,
    bucket: BUCKET,
  };
}

/**
 * Get a profile photo from R2.
 * Returns the object stream and metadata, or null if not found.
 */
export async function getProfilePhoto(key: string) {
  try {
    const head = await r2.send(new HeadObjectCommand({
      Bucket: BUCKET,
      Key: key,
    }));

    const response = await r2.send(new GetObjectCommand({
      Bucket: BUCKET,
      Key: key,
    }));

    return {
      key,
      contentType: head.ContentType,
      contentLength: head.ContentLength,
      lastModified: head.LastModified,
      body: response.Body as unknown as NodeJS.ReadableStream,
    };
  } catch (error) {
    if (isR2NotFound(error)) {
      return null;
    }
    throw error;
  }
}

/**
 * Delete a profile photo from R2.
 */
export async function deleteProfilePhoto(
  key: string,
  profileImageStorage?: ProfileImageStorage,
) {
  if (profileImageStorage) {
    await profileImageStorage.delete(key);
    return;
  }
  await r2.send(new DeleteObjectCommand({
    Bucket: BUCKET,
    Key: key,
  }));
}

export async function profilePhotoExists(
  key: string,
  profileImageStorage?: ProfileImageStorage,
): Promise<boolean> {
  return (await getProfilePhotoMetadata(key, profileImageStorage)) !== null;
}

export async function getProfilePhotoMetadata(
  key: string,
  profileImageStorage?: ProfileImageStorage,
): Promise<ProfilePhotoMetadata | null> {
  if (profileImageStorage) {
    const object = await profileImageStorage.head(key);
    return object
      ? {
          size: object.size,
          contentType: object.httpMetadata?.contentType ?? null,
        }
      : null;
  }
  try {
    const object = await r2.send(new HeadObjectCommand({ Bucket: BUCKET, Key: key }));
    return {
      size: object.ContentLength ?? null,
      contentType: object.ContentType ?? null,
    };
  } catch (error) {
    if (isR2NotFound(error)) {
      return null;
    }
    throw error;
  }
}

/** Encrypted workspace backups are opaque blobs, not database fields. */
export async function putOpaqueBackup(
  key: string,
  payload: string,
  backupStorage?: BackupStorage,
): Promise<void> {
  if (backupStorage) {
    await backupStorage.put(key, payload, {
      httpMetadata: { contentType: 'application/octet-stream' },
    });
    return;
  }
  await r2.send(new PutObjectCommand({
    Bucket: BUCKET,
    Key: key,
    Body: Buffer.from(payload, 'utf8'),
    ContentType: 'application/octet-stream',
  }));
}

export async function getOpaqueBackup(
  key: string,
  backupStorage?: BackupStorage,
): Promise<string | null> {
  if (backupStorage) {
    const object = await backupStorage.get(key);
    return object && 'body' in object ? object.text() : null;
  }
  try {
    const response = await r2.send(new GetObjectCommand({
      Bucket: BUCKET,
      Key: key,
    }));
    if (!response.Body) return null;
    const chunks: Buffer[] = [];
    for await (const chunk of response.Body as AsyncIterable<Uint8Array>) {
      chunks.push(Buffer.from(chunk));
    }
    return Buffer.concat(chunks).toString('utf8');
  } catch (error: any) {
    if (error.name === 'NotFound' || error.$metadata?.httpStatusCode === 404) {
      return null;
    }
    throw error;
  }
}

export async function deleteOpaqueBackup(
  key: string,
  backupStorage?: BackupStorage,
): Promise<void> {
  if (backupStorage) {
    await backupStorage.delete(key);
    return;
  }
  await r2.send(new DeleteObjectCommand({
    Bucket: BUCKET,
    Key: key,
  }));
}

/**
 * Generate a presigned PUT URL for direct browser upload to R2.
 * Returns the URL and the object key.
 */
export async function getProfilePhotoUploadUrl(params: {
  userId: string;
  fileName: string;
  contentType: string;
}) {
  const safeName = params.fileName.replace(/[^a-zA-Z0-9._-]/g, '_');
  const key = `profile-photos/${params.userId}/${Date.now()}-${safeName}`;

  const url = await getSignedUrl(r2, new PutObjectCommand({
    Bucket: BUCKET,
    Key: key,
    ContentType: params.contentType,
  }), { expiresIn: 3600 }); // 1 hour

  return {
    key,
    uploadUrl: url,
    expiresIn: 3600,
  };
}

/**
 * Generate a presigned GET URL for direct browser download from R2.
 */
export async function getProfilePhotoDownloadUrl(key: string, expiresIn = 3600) {
  const url = await getSignedUrl(r2, new GetObjectCommand({
    Bucket: BUCKET,
    Key: key,
  }), { expiresIn });

  return {
    key,
    downloadUrl: url,
    expiresIn,
  };
}

export async function getSaleEvidenceUploadUrl(params: {
  tenantId: string;
  saleKey: string;
  fileName: string;
  contentType: string;
}) {
  const safeName = params.fileName.replace(/[^a-zA-Z0-9._-]/g, '_');
  const key = `profile-photos/${params.tenantId}/sale-evidence/${params.saleKey}/${Date.now()}-${safeName}`;
  const uploadUrl = await getSignedUrl(r2, new PutObjectCommand({
    Bucket: BUCKET,
    Key: key,
    ContentType: params.contentType,
  }), { expiresIn: 3600 });
  return { key, uploadUrl, expiresIn: 3600 };
}

export async function getSaleEvidenceDownloadUrl(key: string, expiresIn = 3600) {
  return {
    key,
    downloadUrl: await getSignedUrl(r2, new GetObjectCommand({
      Bucket: BUCKET,
      Key: key,
    }), { expiresIn }),
    expiresIn,
  };
}

export { BUCKET };
