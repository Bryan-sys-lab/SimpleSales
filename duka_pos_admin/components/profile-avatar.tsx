'use client';

import Image from 'next/image';
import { useState } from 'react';

type ProfileAvatarProps = {
  photoUrl?: string | null;
  label: string;
  size?: 'small' | 'large';
};

export function ProfileAvatar({ photoUrl, label, size = 'large' }: ProfileAvatarProps) {
  const [failedPhotoUrl, setFailedPhotoUrl] = useState<string | null>(null);
  const dimensions = size === 'small' ? 36 : 48;
  const sizeClass = size === 'small' ? 'h-9 w-9 text-xs' : 'h-12 w-12 text-sm';
  const initials = label.split(/\s+/).filter(Boolean).slice(0, 2).map((part) => part[0]).join('').toUpperCase() || 'U';

  if (!photoUrl || failedPhotoUrl === photoUrl) {
    return (
      <span
        className={`flex ${sizeClass} shrink-0 items-center justify-center rounded-full bg-accent-100 font-semibold text-accent-900 ring-1 ring-base-200`}
        aria-label={`No profile photo for ${label}`}
        role="img"
      >
        {initials}
      </span>
    );
  }

  return (
    <Image
      src={photoUrl}
      alt={`${label} profile photo`}
      width={dimensions}
      height={dimensions}
      unoptimized
      className={`${sizeClass} shrink-0 rounded-full object-cover ring-1 ring-base-200`}
      referrerPolicy="no-referrer"
      onError={() => setFailedPhotoUrl(photoUrl)}
    />
  );
}
