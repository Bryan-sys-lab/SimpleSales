import { describe, expect, it } from "vitest";
import {
  createCloudflareEmailTransport,
  setCloudflareEmailBinding,
} from "../lib/email_sender";

describe("verification email branding", () => {
  it("uses the native Worker email binding without a REST token", async () => {
    let sent: any;
    setCloudflareEmailBinding({
      send: async (message) => {
        sent = message;
      },
    });
    const transport = createCloudflareEmailTransport({
      accountId: "",
      apiToken: "",
    });

    await transport.send({
      to: "owner@example.com",
      code: "123456",
      ttlMinutes: 10,
    });

    expect(sent.to).toBe("owner@example.com");
    expect(sent.html).toContain("123456");
    setCloudflareEmailBinding(null);
  });

  it("embeds the Nerva logo inline and formats a selectable code", async () => {
    setCloudflareEmailBinding(null);
    let sent: any;
    const transport = createCloudflareEmailTransport({
      accountId: "account-1",
      apiToken: "token-1",
      appName: "SimpleSales",
      post: async (_url, init) => {
        sent = JSON.parse(init.body);
        return { status: 200, text: async () => "" };
      },
    });

    await transport.send({
      to: "owner@example.com",
      code: "123456",
      shopName: "Main shop",
      ttlMinutes: 10,
    });

    expect(sent.html).toContain("cid:nerva-logo");
    expect(sent.html).toContain("123456");
    expect(sent.html).toContain("font-family:ui-monospace");
    expect(sent.html).not.toContain("NERVA_LOGO_URL");
    expect(sent.subject).toContain("verification code");
    expect(sent.text).not.toMatch(/voucher/i);
    expect(sent.html).not.toMatch(/voucher/i);
    expect(sent.to).toEqual(["owner@example.com"]);
    expect(sent.attachments).toEqual([
      expect.objectContaining({
        filename: "nerva-wordmark.png",
        type: "image/png",
        disposition: "inline",
        contentId: "nerva-logo",
        content: expect.stringMatching(/^[A-Za-z0-9+/=]+$/),
      }),
    ]);
  });

  it("escapes dynamic email copy before putting it in HTML", async () => {
    setCloudflareEmailBinding(null);
    let sent: any;
    const transport = createCloudflareEmailTransport({
      accountId: "account-1",
      apiToken: "token-1",
      appName: "<Shop>",
      post: async (_url, init) => {
        sent = JSON.parse(init.body);
        return { status: 200, text: async () => "" };
      },
    });
    await transport.send({
      to: "owner@example.com",
      code: "<1234>",
      ttlMinutes: 10,
    });
    expect(sent.html).toContain("&lt;Shop&gt;");
    expect(sent.html).toContain("&lt;1234&gt;");
    expect(sent.html).not.toContain("<Shop>");
  });

  it("delivers an administrator-issued voucher without an expiry date", async () => {
    setCloudflareEmailBinding(null);
    let sent: any;
    const transport = createCloudflareEmailTransport({
      accountId: "account-1",
      apiToken: "token-1",
      post: async (_url, init) => {
        sent = JSON.parse(init.body);
        return { status: 200, text: async () => "" };
      },
    });

    await transport.send({
      kind: "access_voucher",
      to: "owner@example.com",
      code: "SS-ADMIN-ISSUED",
      durationMonths: 3,
    });

    expect(sent.subject).toContain("access voucher");
    expect(sent.text).toContain("SS-ADMIN-ISSUED");
    expect(sent.text).toContain("3 months");
    expect(sent.text).toContain("does not expire");
    expect(sent.html).toContain("SS-ADMIN-ISSUED");
    expect(sent.html).toContain("3 months");
    expect(sent.html).toContain("Claim voucher");
  });

  it("explains that a discount voucher requires payment and applies once", async () => {
    setCloudflareEmailBinding(null);
    let sent: any;
    const transport = createCloudflareEmailTransport({
      accountId: "account-1",
      apiToken: "token-1",
      post: async (_url, init) => {
        sent = JSON.parse(init.body);
        return { status: 200, text: async () => "" };
      },
    });

    await transport.send({
      kind: "access_voucher",
      to: "owner@example.com",
      code: "SS-DISCOUNT-CODE",
      voucherType: "discount",
      durationMonths: 6,
      discountPercent: 25,
    });

    expect(sent.subject).toContain("25%");
    expect(sent.text).toContain("25% off the set price");
    expect(sent.text).toContain("does not grant free access");
    expect(sent.html).toContain("matching plan checkout");
  });

  it('sends escaped security summaries without event metadata', async () => {
    setCloudflareEmailBinding(null);
    let sent: any;
    const transport = createCloudflareEmailTransport({
      accountId: 'account-1',
      apiToken: 'token-1',
      post: async (_url, init) => {
        sent = JSON.parse(init.body);
        return { status: 200, text: async () => '' };
      },
    });

    await transport.send({
      kind: 'security_alert',
      to: 'dev@nerva.co.ke',
      urgency: 'urgent',
      periodStart: '2026-12-02T08:00:00.000Z',
      periodEnd: '2026-12-02T08:15:00.000Z',
      totalEvents: 1,
      eventCounts: [{ eventType: '<admin_login_failure>', outcome: 'failure', count: 1 }],
      hasMore: false,
      adminUrl: 'https://admin.example.test/security',
    });

    expect(sent.to).toEqual(['dev@nerva.co.ke']);
    expect(sent.subject).toContain('High-risk security activity');
    expect(sent.html).toContain('&lt;admin_login_failure&gt;');
    expect(sent.html).not.toContain('<admin_login_failure>');
    expect(sent.text).toContain('Recorded security events: 1');
    expect(sent.text).not.toMatch(/authorization|password|token|ip address/i);
  });
});
