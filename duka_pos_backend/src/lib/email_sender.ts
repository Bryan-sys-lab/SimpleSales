/**
 * Verification email, sent through Cloudflare Email Service.
 *
 * Keys live only in this process; the app asks the server to send the mail.
 */
import {
  NERVA_LOGO_BASE64,
  NERVA_LOGO_CONTENT_ID,
  NERVA_LOGO_FILENAME,
  NERVA_LOGO_MIME_TYPE,
} from "./nerva_logo";

export type VerificationEmail = {
  kind?: 'verification';
  to: string;
  code: string;
  shopName?: string;
  ttlMinutes: number;
};

export type AccessVoucherEmail = {
  kind: 'access_voucher';
  to: string;
  code: string;
  durationMonths: number;
  voucherType?: 'access' | 'discount';
  discountPercent?: number;
};

export type AdminKeyEmail = {
  kind: 'admin_key';
  to: string;
  key: string;
  email: string;
};

export type SecurityAlertEmail = {
  kind: 'security_alert';
  to: string;
  urgency: 'urgent' | 'digest';
  periodStart: string;
  periodEnd: string;
  totalEvents: number;
  eventCounts: Array<{
    eventType: string;
    outcome: string;
    count: number;
  }>;
  hasMore: boolean;
  adminUrl?: string;
};

export type EmailMessage =
  | VerificationEmail
  | AccessVoucherEmail
  | AdminKeyEmail
  | SecurityAlertEmail;

export type EmailTransport = (message: EmailMessage) => Promise<void>;

/** Native Cloudflare Email Sending binding exposed by a Worker. */
export type CloudflareEmailBinding = {
  send: (message: Record<string, unknown>) => Promise<unknown>;
};

let nativeEmailBinding: CloudflareEmailBinding | null = null;

/**
 * Installs the Worker Email Sending binding for the current isolate.
 *
 * The REST API token is intentionally only a fallback. Deployment tokens often
 * have Workers permissions but not Email Sending permissions, which previously
 * made account verification fail even though the Worker itself was healthy.
 */
export function setCloudflareEmailBinding(
  binding: CloudflareEmailBinding | null,
): void {
  nativeEmailBinding = binding;
}

export type CloudflareEmailOptions = {
  accountId: string;
  apiToken: string;
  from?: string;
  appName?: string;
  /** Injectable for tests; the default is global fetch. */
  post?: (
    url: string,
    init: { method: string; headers: Record<string, string>; body: string },
  ) => Promise<{ status: number; text: () => Promise<string> }>;
};

export const CLOUDFLARE_EMAIL_ENDPOINT = (accountId: string) =>
  `https://api.cloudflare.com/client/v4/accounts/${accountId}/email/sending/send`;

export class EmailSendError extends Error {
  readonly status: number;
  constructor(status: number) {
    super(`Email provider refused the message (${status})`);
    this.name = "EmailSendError";
    this.status = status;
  }
}

const DEFAULT_FROM = "security@nerva.co.ke";

export function createCloudflareEmailTransport(
  options: CloudflareEmailOptions,
): { configured: boolean; send: EmailTransport } {
  const from = options.from || DEFAULT_FROM;
  const post =
    options.post ??
    (async (url, init) => {
      const response = await fetch(url, init as RequestInit);
      return { status: response.status, text: () => response.text() };
    });

  const configured = Boolean(
    nativeEmailBinding || (options.accountId && options.apiToken && from),
  );

  const buildBody = (message: EmailMessage) => {
    const appName = options.appName ?? "SimpleSales";
    const logoHtml = `<img src="cid:${NERVA_LOGO_CONTENT_ID}" alt="Nerva" width="180" style="display:block;width:180px;height:auto;margin:0 auto 28px;border:0;" />`;
    const escapeHtml = (value: string) =>
      value
        .replaceAll("&", "&amp;")
        .replaceAll("<", "&lt;")
        .replaceAll(">", "&gt;")
        .replaceAll('"', "&quot;")
        .replaceAll("'", "&#39;");
    const safeAppName = escapeHtml(appName);
    if (message.kind === 'admin_key') {
      const safeKey = escapeHtml(message.key);
      const subject = `${appName} — your administrator key`;
      const text = [
        appName,
        '',
        'Your administrator key is ready',
        '',
        `Account: ${message.email}`,
        `Key: ${message.key}`,
        '',
        'Copy the key exactly. Spaces are not part of the key.',
        'If you did not expect this message, contact SimpleSales support.',
      ].join('\n');
      const html = `<!DOCTYPE html>
<html lang="en">
<head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head>
<body style="margin:0;padding:0;background:#f3f5f7;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Arial,sans-serif;color:#1b1d21;">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f3f5f7;padding:32px 12px;">
    <tr><td align="center">
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:520px;background:#ffffff;border:1px solid #e5e7eb;border-radius:18px;padding:40px 36px;">
        <tr><td align="center" style="padding-bottom:4px;">${logoHtml}</td></tr>
        <tr><td style="font-size:24px;line-height:1.25;font-weight:750;color:#111;padding-bottom:16px;">Your administrator key is ready</td></tr>
        <tr><td style="font-size:15px;line-height:1.6;color:#4b5563;padding-bottom:20px;">Account: ${escapeHtml(message.email)}</td></tr>
        <tr><td align="center" style="padding:4px 0 20px;">
          <div style="display:inline-block;background:#f1f5f9;border:1px solid #e2e8f0;border-radius:12px;padding:18px 24px;font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:16px;line-height:1.2;font-weight:800;letter-spacing:1px;color:#111;word-break:break-all;">${safeKey}</div>
        </td></tr>
        <tr><td style="font-size:13px;line-height:1.6;color:#4b5563;">Copy the key exactly. Spaces are not part of the key.</td></tr>
        <tr><td style="font-size:12px;line-height:1.5;color:#9ca3af;padding-top:24px;"><em>If you did not expect this message, contact SimpleSales support.</em></td></tr>
      </table>
    </td></tr>
  </table>
</body>
</html>`.trim();
      return {
        to: [message.to],
        from,
        subject,
        text,
        html,
        attachments: [
          {
            content: NERVA_LOGO_BASE64,
            filename: NERVA_LOGO_FILENAME,
            type: NERVA_LOGO_MIME_TYPE,
            disposition: 'inline',
            contentId: NERVA_LOGO_CONTENT_ID,
          },
        ],
      };
    }

    if (message.kind === "access_voucher") {
      const safeVoucher = escapeHtml(message.code);
      const duration = `${message.durationMonths} month${message.durationMonths === 1 ? "" : "s"}`;
      const isDiscount = message.voucherType === 'discount';
      const discountPercent = message.discountPercent ?? 0;
      const subject = isDiscount
        ? `${appName} — your ${discountPercent}% subscription discount`
        : `${appName} — your access voucher`;
      const title = isDiscount
        ? 'Your subscription discount voucher is ready'
        : 'Your access voucher is ready';
      const description = isDiscount
        ? `Your administrator issued ${discountPercent}% off the set subscription price for a ${duration} plan. Claiming the code saves the discount for your next checkout; complete payment to activate access.`
        : `Your administrator has issued ${duration} of SimpleSales access.`;
      const instructions = isDiscount
        ? 'This code does not expire. After claiming, the discount is applied once to the matching plan checkout; it does not grant free access.'
        : 'This code does not expire. Its access period starts when claimed. Open the SimpleSales paywall and tap <strong>Claim voucher</strong>, or enter the code manually.';
      const text = [
        appName,
        "",
        title,
        "",
        `Voucher: ${message.code}`,
        isDiscount ? `Discount: ${discountPercent}% off the set price` : `Access duration: ${duration}`,
        isDiscount
          ? `Discounted plan term: ${duration}. This code does not expire. Claim it in the app, then complete payment to activate access.`
          : "This code does not expire. Its access period begins when you claim it in the app.",
        isDiscount
          ? "The discount is applied once to the matching plan checkout and does not grant free access."
          : "Open the SimpleSales paywall and choose Claim voucher, or enter the code manually.",
        "",
        "If you did not expect this message, contact SimpleSales support.",
      ].join("\n");
      const html = `<!DOCTYPE html>
<html lang="en">
<head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head>
<body style="margin:0;padding:0;background:#f3f5f7;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Arial,sans-serif;color:#1b1d21;">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f3f5f7;padding:32px 12px;">
    <tr><td align="center">
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:520px;background:#ffffff;border:1px solid #e5e7eb;border-radius:18px;padding:40px 36px;">
        <tr><td align="center" style="padding-bottom:4px;">${logoHtml}</td></tr>
        <tr><td style="font-size:24px;line-height:1.25;font-weight:750;color:#111;padding-bottom:16px;">${escapeHtml(title)}</td></tr>
        <tr><td style="font-size:15px;line-height:1.6;color:#4b5563;padding-bottom:20px;">${escapeHtml(description)}</td></tr>
        <tr><td align="center" style="padding:4px 0 20px;">
          <div style="display:inline-block;background:#f1f5f9;border:1px solid #e2e8f0;border-radius:12px;padding:18px 24px;font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:20px;line-height:1.2;font-weight:800;letter-spacing:1px;color:#111;">${safeVoucher}</div>
        </td></tr>
        <tr><td style="font-size:13px;line-height:1.6;color:#4b5563;">${instructions}</td></tr>
        <tr><td style="font-size:12px;line-height:1.5;color:#9ca3af;padding-top:24px;"><em>If you did not expect this message, contact SimpleSales support.</em></td></tr>
      </table>
    </td></tr>
  </table>
</body>
</html>`.trim();
      return {
        to: [message.to],
        from,
        subject,
        text,
        html,
        attachments: [
          {
            content: NERVA_LOGO_BASE64,
            filename: NERVA_LOGO_FILENAME,
            type: NERVA_LOGO_MIME_TYPE,
            disposition: "inline",
            contentId: NERVA_LOGO_CONTENT_ID,
          },
        ],
      };
    }

    if (message.kind === 'security_alert') {
      const title = message.urgency === 'urgent'
        ? 'High-risk security activity detected'
        : 'Security activity digest';
      const eventLines = message.eventCounts.map(({ eventType, outcome, count }) =>
        `${eventType} (${outcome}): ${count}`,
      );
      const text = [
        appName,
        '',
        title,
        '',
        `Period: ${message.periodStart} to ${message.periodEnd}`,
        `Recorded security events: ${message.totalEvents}`,
        '',
        ...eventLines,
        ...(message.hasMore ? ['', 'More events are queued for a later notification.'] : []),
        ...(message.adminUrl ? ['', `Review activity: ${message.adminUrl}`] : []),
        '',
        'This notification contains event summaries only. It does not include account credentials, network addresses, or device identifiers.',
      ].join('\n');
      const rows = message.eventCounts.map(({ eventType, outcome, count }) =>
        `<tr><td style="padding:8px 12px;border-bottom:1px solid #e5e7eb;">${escapeHtml(eventType)}</td><td style="padding:8px 12px;border-bottom:1px solid #e5e7eb;">${escapeHtml(outcome)}</td><td style="padding:8px 12px;border-bottom:1px solid #e5e7eb;text-align:right;">${count}</td></tr>`,
      ).join('');
      const reviewLink = message.adminUrl
        ? `<p style="font-size:14px;line-height:1.6;"><a href="${escapeHtml(message.adminUrl)}">Review security activity in the admin app</a></p>`
        : '';
      const html = `<!DOCTYPE html>
<html lang="en">
<head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head>
<body style="margin:0;padding:24px;background:#f3f5f7;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Arial,sans-serif;color:#1b1d21;">
  <main style="max-width:680px;margin:0 auto;background:#fff;border:1px solid #e5e7eb;border-radius:16px;padding:28px;">
    <h1 style="font-size:22px;line-height:1.3;margin:0 0 12px;">${escapeHtml(title)}</h1>
    <p style="font-size:14px;line-height:1.6;color:#4b5563;">${escapeHtml(appName)} recorded ${message.totalEvents} security events from ${escapeHtml(message.periodStart)} to ${escapeHtml(message.periodEnd)}.</p>
    <table style="width:100%;border-collapse:collapse;font-size:13px;text-align:left;">
      <thead><tr><th style="padding:8px 12px;border-bottom:2px solid #d1d5db;">Event</th><th style="padding:8px 12px;border-bottom:2px solid #d1d5db;">Outcome</th><th style="padding:8px 12px;border-bottom:2px solid #d1d5db;text-align:right;">Count</th></tr></thead>
      <tbody>${rows}</tbody>
    </table>
    ${message.hasMore ? '<p style="font-size:13px;color:#7c2d12;">More events are queued for a later notification.</p>' : ''}
    ${reviewLink}
    <p style="font-size:12px;line-height:1.5;color:#6b7280;">This notification contains event summaries only. It does not include account credentials, network addresses, or device identifiers.</p>
  </main>
</body>
</html>`.trim();
      return {
        to: [message.to],
        from,
        subject: `${appName} security: ${title}`,
        text,
        html,
      };
    }

    const subject = `${appName} — your verification code`;
    const safeCode = escapeHtml(message.code);

    const text = [
      `${appName}`,
      "",
      "Confirm your account",
      "",
      "Hi,",
      "",
      "You're almost there. Enter the verification code below to confirm your email address.",
      "",
      message.code,
      "",
      `Expires in ${message.ttlMinutes} minutes`,
      "",
      "If you didn't request this code, no action is required. For your security, never share your verification code with anyone.",
      "",
      `Thank you for choosing ${appName}.`,
      "",
      `${appName} Security`,
      "",
      "This is an automated security email. Please do not reply.",
    ].join("\n");

    const html = `<!DOCTYPE html>
<html lang="en">
<head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head>
<body style="margin:0;padding:0;background:#f3f5f7;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Arial,sans-serif;color:#1b1d21;">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f3f5f7;padding:32px 12px;">
    <tr><td align="center">
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:520px;background:#ffffff;border:1px solid #e5e7eb;border-radius:18px;padding:40px 36px;">
        <tr><td align="center" style="padding-bottom:4px;">
          ${logoHtml}
        </td></tr>
        <tr><td style="font-size:24px;line-height:1.25;font-weight:750;color:#111;padding-bottom:16px;">Confirm your account</td></tr>
        <tr><td style="font-size:15px;line-height:1.6;color:#4b5563;padding-bottom:24px;">Hi,<br><br>You're almost there. Enter the verification code below to confirm your email address.</td></tr>
        <tr><td align="center" style="padding:4px 0 24px;">
          <div style="display:inline-block;background:#f1f5f9;border:1px solid #e2e8f0;border-radius:12px;padding:18px 30px;font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:30px;line-height:1;font-weight:800;letter-spacing:8px;color:#111;">${safeCode}</div>
        </td></tr>
        <tr><td style="font-size:13px;line-height:1.5;color:#6b7280;padding-bottom:24px;">Expires in ${message.ttlMinutes} minutes.</td></tr>
        <tr><td style="font-size:13px;line-height:1.5;color:#6b7280;padding-bottom:24px;">If you didn't request this code, no action is required. For your security, never share your verification code with anyone.</td></tr>
        <tr><td style="font-size:13px;line-height:1.5;color:#374151;padding-bottom:8px;">Thank you for choosing <strong>${safeAppName}</strong>.</td></tr>
        <tr><td style="font-size:12px;line-height:1.5;color:#9ca3af;"><em>This is an automated security email. Please do not reply.</em></td></tr>
      </table>
    </td></tr>
  </table>
</body>
</html>`.trim();

    return {
      // Cloudflare's structured Email Sending REST API accepts recipients as
      // an array. Sending the single address as a string makes the provider
      // reject the entire verification message before delivery.
      to: [message.to],
      from,
      subject,
      text,
      html,
      attachments: [
        {
          content: NERVA_LOGO_BASE64,
          filename: NERVA_LOGO_FILENAME,
          type: NERVA_LOGO_MIME_TYPE,
          disposition: "inline",
          contentId: NERVA_LOGO_CONTENT_ID,
        },
      ],
    };
  };

  return {
    configured,
    send: async (message: EmailMessage) => {
      const body = buildBody(message);
      if (nativeEmailBinding) {
        // The Worker binding accepts a single address directly; the REST
        // structured API uses the recipient array below.
        await nativeEmailBinding.send({ ...body, to: message.to });
        return;
      }
      const url = CLOUDFLARE_EMAIL_ENDPOINT(options.accountId);
      const response = await post(url, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${options.apiToken}`,
        },
        body: JSON.stringify(body),
      });
      if (response.status < 200 || response.status >= 300) {
        throw new EmailSendError(response.status);
      }
    },
  };
}

// Backwards-compatible alias while callers migrate.
export const createEmailJsTransport = createCloudflareEmailTransport;
