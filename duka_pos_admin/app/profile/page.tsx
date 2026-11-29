'use client';

import Image from 'next/image';
import { useCallback, useEffect, useRef, useState, type FormEvent, type ChangeEvent } from 'react';
import { ShellLayout } from '@/components/layout';
import { fetchJson } from '@/lib/api';

const MAX_PHOTO_BYTES = 5 * 1024 * 1024;
const PHOTO_TYPES = new Set(['image/jpeg', 'image/png', 'image/webp']);

type AdminProfile = {
  displayName: string | null;
  jobTitle: string | null;
  bio: string | null;
  photoUrl: string | null;
};

type AdminAccount = {
  email: string | null;
  phone: string | null;
  department: string;
  role: string;
};

type ProfileResponse = { profile: AdminProfile; account: AdminAccount };

function initialsFor(value: string): string {
  return value
    .trim()
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((part) => part[0]?.toUpperCase() ?? '')
    .join('') || '?';
}

export default function ProfilePage() {
  const [profile, setProfile] = useState<AdminProfile | null>(null);
  const [account, setAccount] = useState<AdminAccount | null>(null);
  const [displayName, setDisplayName] = useState('');
  const [jobTitle, setJobTitle] = useState('');
  const [bio, setBio] = useState('');
  const [selectedPhoto, setSelectedPhoto] = useState<File | null>(null);
  const [photoPreview, setPhotoPreview] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [photoBusy, setPhotoBusy] = useState(false);
  const [confirmPhotoRemoval, setConfirmPhotoRemoval] = useState(false);
  const [error, setError] = useState('');
  const [message, setMessage] = useState('');
  const photoInputRef = useRef<HTMLInputElement>(null);

  const loadProfile = useCallback(async () => {
    setLoading(true);
    setError('');
    try {
      const result = await fetchJson<ProfileResponse>('/api/admin/profile');
      setProfile(result.profile);
      setAccount(result.account);
      setDisplayName(result.profile.displayName ?? '');
      setJobTitle(result.profile.jobTitle ?? '');
      setBio(result.profile.bio ?? '');
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not load your profile.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadProfile();
  }, [loadProfile]);

  useEffect(() => {
    document.title = 'My Profile | Duka POS Admin';
  }, []);

  useEffect(() => {
    if (!selectedPhoto) {
      setPhotoPreview(profile?.photoUrl ?? null);
      return;
    }
    const objectUrl = URL.createObjectURL(selectedPhoto);
    setPhotoPreview(objectUrl);
    return () => URL.revokeObjectURL(objectUrl);
  }, [profile?.photoUrl, selectedPhoto]);

  function choosePhoto(event: ChangeEvent<HTMLInputElement>) {
    const file = event.target.files?.[0] ?? null;
    setError('');
    setMessage('');
    if (!file) {
      setSelectedPhoto(null);
      return;
    }
    if (!PHOTO_TYPES.has(file.type)) {
      setSelectedPhoto(null);
      event.target.value = '';
      setError('Choose a JPEG, PNG, or WebP image.');
      return;
    }
    if (file.size < 1 || file.size > MAX_PHOTO_BYTES) {
      setSelectedPhoto(null);
      event.target.value = '';
      setError('Choose an image smaller than 5 MB.');
      return;
    }
    setConfirmPhotoRemoval(false);
    setSelectedPhoto(file);
  }

  async function uploadPhoto(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!selectedPhoto) return;
    setPhotoBusy(true);
    setError('');
    setMessage('');
    try {
      const upload = await fetchJson<{ key: string; uploadUrl: string }>(
        '/api/admin/profile/photo/upload-url',
        {
          method: 'POST',
          body: JSON.stringify({
            fileName: selectedPhoto.name,
            contentType: selectedPhoto.type,
          }),
        },
      );
      const response = await fetch(upload.uploadUrl, {
        method: 'PUT',
        headers: { 'Content-Type': selectedPhoto.type },
        body: selectedPhoto,
      });
      if (!response.ok) {
        throw new Error(`The photo upload failed (${response.status}). Please try again.`);
      }
      await fetchJson('/api/admin/profile/photo/confirm', {
        method: 'POST',
        body: JSON.stringify({ key: upload.key }),
      });
      setSelectedPhoto(null);
      if (photoInputRef.current) photoInputRef.current.value = '';
      await loadProfile();
      setMessage('Your profile photo has been updated.');
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not upload your profile photo.');
    } finally {
      setPhotoBusy(false);
    }
  }

  async function removePhoto() {
    setPhotoBusy(true);
    setError('');
    setMessage('');
    try {
      await fetchJson('/api/admin/profile/photo', { method: 'DELETE' });
      setSelectedPhoto(null);
      if (photoInputRef.current) photoInputRef.current.value = '';
      setConfirmPhotoRemoval(false);
      await loadProfile();
      setMessage('Your profile photo has been removed.');
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not remove your profile photo.');
    } finally {
      setPhotoBusy(false);
    }
  }

  async function saveProfile(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setSaving(true);
    setError('');
    setMessage('');
    try {
      const result = await fetchJson<{ profile: Omit<AdminProfile, 'photoUrl'> }>(
        '/api/admin/profile',
        {
          method: 'PATCH',
          body: JSON.stringify({ displayName, jobTitle, bio }),
        },
      );
      setProfile((current) => current
        ? { ...current, ...result.profile }
        : current);
      setMessage('Your profile details have been saved.');
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Could not save your profile.');
    } finally {
      setSaving(false);
    }
  }

  const accountName = profile?.displayName?.trim() || account?.email || 'Administrator';

  return (
    <ShellLayout>
      <div className="mx-auto max-w-5xl space-y-6">
        <header>
          <p className="text-sm font-semibold text-accent-800">Account</p>
          <h1 className="mt-1 text-2xl font-semibold tracking-tight text-base-900">My profile</h1>
          <p className="mt-2 text-sm text-base-600">
            Manage the personal details shown to your administrator team. Your sign-in email, department, and access role are managed separately.
          </p>
        </header>

        {error && <p role="alert" className="rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">{error}</p>}
        {message && <p role="status" className="rounded-lg border border-green-200 bg-green-50 p-3 text-sm text-green-800">{message}</p>}

        {loading && !profile ? (
          <p role="status" className="card p-5 text-sm text-base-600">Loading your profile…</p>
        ) : !profile || !account ? (
          <section className="card space-y-3 p-5">
            <p className="text-sm text-base-700">Your profile could not be loaded.</p>
            <button type="button" className="button-secondary min-h-12" onClick={() => void loadProfile()}>
              Try again
            </button>
          </section>
        ) : (
          <div className="grid gap-6 lg:grid-cols-[minmax(0,1.4fr)_minmax(16rem,0.8fr)]">
            <div className="space-y-6">
              <section className="card space-y-5 p-5" aria-labelledby="profile-photo-heading">
                <div>
                  <h2 id="profile-photo-heading" className="text-lg font-semibold text-base-900">Profile photo</h2>
                  <p className="mt-1 text-sm text-base-600">
                    Choose a JPEG, PNG, or WebP image up to 5 MB. It is stored in the Profile Photos R2 bucket.
                  </p>
                </div>

                <div className="flex flex-col gap-5 sm:flex-row sm:items-center">
                  <div className="flex size-28 shrink-0 items-center justify-center overflow-hidden rounded-full bg-base-100 text-2xl font-semibold text-base-600 ring-1 ring-base-200">
                    {photoPreview ? (
                      <Image
                        src={photoPreview}
                        alt={`${accountName}'s profile photo`}
                        width={112}
                        height={112}
                        unoptimized
                        className="size-full object-cover"
                      />
                    ) : (
                      <span aria-label="No profile photo" role="img">{initialsFor(accountName)}</span>
                    )}
                  </div>

                  <form aria-labelledby="profile-photo-heading" className="min-w-0 flex-1 space-y-3" onSubmit={uploadPhoto}>
                    <label className="label" htmlFor="profile-photo">Choose a profile photo</label>
                    <input
                      ref={photoInputRef}
                      id="profile-photo"
                      name="profilePhoto"
                      type="file"
                      accept="image/jpeg,image/png,image/webp"
                      aria-describedby="profile-photo-hint"
                      onChange={choosePhoto}
                      disabled={photoBusy}
                      className="input min-h-12 w-full"
                    />
                    <p id="profile-photo-hint" className="text-xs text-base-500">
                      The selected image uploads directly to R2 after you choose Upload photo.
                    </p>
                    <div className="flex flex-wrap gap-3">
                      <button
                        type="submit"
                        className="button-primary min-h-12"
                        disabled={!selectedPhoto || photoBusy}
                        aria-busy={photoBusy}
                      >
                        {photoBusy ? 'Uploading…' : 'Upload photo'}
                      </button>
                      {profile.photoUrl && !confirmPhotoRemoval && (
                        <button
                          type="button"
                          className="button-secondary min-h-12"
                          disabled={photoBusy}
                          onClick={() => setConfirmPhotoRemoval(true)}
                        >
                          Remove photo
                        </button>
                      )}
                    </div>
                    {confirmPhotoRemoval && (
                      <div role="group" aria-labelledby="remove-photo-confirmation" className="space-y-2 rounded-lg border border-base-200 p-3">
                        <p id="remove-photo-confirmation" className="text-sm text-base-700">Remove your current profile photo?</p>
                        <div className="flex gap-3">
                          <button type="button" className="button-secondary min-h-12" onClick={() => setConfirmPhotoRemoval(false)} disabled={photoBusy}>
                            Keep photo
                          </button>
                          <button type="button" className="button-secondary min-h-12" onClick={() => void removePhoto()} disabled={photoBusy} aria-busy={photoBusy}>
                            {photoBusy ? 'Removing…' : 'Confirm removal'}
                          </button>
                        </div>
                      </div>
                    )}
                  </form>
                </div>
              </section>

              <section className="card space-y-5 p-5" aria-labelledby="profile-details-heading">
                <div>
                  <h2 id="profile-details-heading" className="text-lg font-semibold text-base-900">Profile details</h2>
                  <p className="mt-1 text-sm text-base-600">These details are visible only in the administrator dashboard.</p>
                </div>
                <form aria-labelledby="profile-details-heading" className="space-y-5" onSubmit={saveProfile}>
                  <div className="flex flex-col gap-2">
                    <label className="label" htmlFor="profile-display-name">Display name</label>
                    <input
                      id="profile-display-name"
                      name="displayName"
                      type="text"
                      autoComplete="name"
                      maxLength={80}
                      value={displayName}
                      onChange={(event) => setDisplayName(event.target.value)}
                      className="input min-h-12"
                    />
                  </div>
                  <div className="flex flex-col gap-2">
                    <label className="label" htmlFor="profile-job-title">Job title</label>
                    <input
                      id="profile-job-title"
                      name="jobTitle"
                      type="text"
                      autoComplete="organization-title"
                      maxLength={100}
                      value={jobTitle}
                      onChange={(event) => setJobTitle(event.target.value)}
                      className="input min-h-12"
                    />
                  </div>
                  <div className="flex flex-col gap-2">
                    <label className="label" htmlFor="profile-bio">About</label>
                    <textarea
                      id="profile-bio"
                      name="bio"
                      rows={4}
                      maxLength={500}
                      value={bio}
                      onChange={(event) => setBio(event.target.value)}
                      aria-describedby="profile-bio-hint"
                      className="input min-h-28 resize-y py-3"
                    />
                    <p id="profile-bio-hint" className="text-xs text-base-500">A short introduction, up to 500 characters.</p>
                  </div>
                  <button type="submit" className="button-primary min-h-12" disabled={saving} aria-busy={saving}>
                    {saving ? 'Saving…' : 'Save profile'}
                  </button>
                </form>
              </section>
            </div>

            <aside className="card h-fit space-y-4 p-5" aria-labelledby="account-details-heading">
              <div>
                <h2 id="account-details-heading" className="text-lg font-semibold text-base-900">Administrator account</h2>
                <p className="mt-1 text-sm text-base-600">Managed by your system administrator.</p>
              </div>
              <dl className="space-y-4 text-sm">
                <div>
                  <dt className="text-xs font-medium text-base-500">Sign-in email</dt>
                  <dd className="mt-1 break-words text-base-900">{account.email ?? 'Hidden for privacy'}</dd>
                </div>
                <div>
                  <dt className="text-xs font-medium text-base-500">Phone</dt>
                  <dd className="mt-1 text-base-900">{account.phone || 'Hidden for privacy'}</dd>
                </div>
                <div>
                  <dt className="text-xs font-medium text-base-500">Department</dt>
                  <dd className="mt-1 text-base-900">{account.department}</dd>
                </div>
                <div>
                  <dt className="text-xs font-medium text-base-500">Access role</dt>
                  <dd className="mt-1 capitalize text-base-900">{account.role.replaceAll('_', ' ')}</dd>
                </div>
              </dl>
            </aside>
          </div>
        )}
      </div>
    </ShellLayout>
  );
}
