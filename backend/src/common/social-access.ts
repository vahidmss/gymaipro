import { ForbiddenException } from '@nestjs/common';

export const pairKey = (a: string, b: string) => [a, b].sort().join(':');
export const identitySelect = { id: true, username: true, role: true,
  profile: { select: { firstName: true, lastName: true, displayName: true, avatarUrl: true } } } as const;
export function identityRow(user: any) {
  return { id: user.id, auth_user_id: user.id, username: user.username,
    first_name: user.profile?.firstName, last_name: user.profile?.lastName,
    full_name: user.profile?.displayName, avatar_url: user.profile?.avatarUrl, role: user.role?.toLowerCase() };
}
export async function assertNotBlocked(prisma: any, a: string, b: string) {
  const block = await prisma.userBlock.findFirst({ where: { OR: [
    { blockerId: a, blockedId: b }, { blockerId: b, blockedId: a },
  ] } });
  if (block) throw new ForbiddenException('ارتباط با این کاربر مسدود است');
}
