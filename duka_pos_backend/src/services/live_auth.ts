import { prisma } from '../lib/prisma';

export async function hasActiveTenantMembership(userId: string, tenantId: string): Promise<boolean> {
  const profile = await prisma.profile.findFirst({
    where: {
      userId,
      tenantId,
      active: true,
      deletedAt: null,
      tenant: { deletedAt: null },
    },
    select: { id: true },
  });
  return profile !== null;
}
