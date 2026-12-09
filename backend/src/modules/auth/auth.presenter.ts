import type { RoleName } from "../../generated/prisma/client.js";

/**
 * Frontend-facing auth role labels (ADR-0003).
 * Storage remains Prisma RoleName SCREAMING_SNAKE; mapping happens at the HTTP boundary.
 */
export type PublicAuthRole = "attendee" | "organizer" | "vendor" | "admin";

const ROLE_TO_PUBLIC: Record<RoleName, PublicAuthRole> = {
  ATTENDEE: "attendee",
  ORGANIZER: "organizer",
  VENDOR: "vendor",
  ADMIN: "admin",
};

export type PublicAuthUser = {
  id: string;
  name: string;
  nameAr?: string;
  email: string;
  phone?: string;
  avatar: string;
  role: PublicAuthRole;
  jobTitle?: string;
  company?: string;
  city?: string;
  country?: string;
  bio?: string;
  interests: string[];
  notificationsEnabled: boolean;
  emailUpdates: boolean;
  smsTickets: boolean;
  twoFactorEnabled: boolean;
  joinedDate: string;
};

export type AuthUserSource = {
  id: number;
  name: string;
  email: string;
  phone?: string | null;
  createdAt?: Date | null;
  role: RoleName | { name: RoleName };
  customer?: { city?: string | null; preferencesJson?: unknown } | null;
  organizer?: { organizationName?: string | null } | null;
  executionCompany?: { companyName?: string | null } | null;
};

function resolveRoleName(role: AuthUserSource["role"]): RoleName {
  return typeof role === "string" ? role : role.name;
}

function readInterests(preferencesJson: unknown): string[] {
  if (!preferencesJson || typeof preferencesJson !== "object") return [];
  const interests = (preferencesJson as { interests?: unknown }).interests;
  if (!Array.isArray(interests)) return [];
  return interests.filter((item): item is string => typeof item === "string");
}

/**
 * Present a Prisma user row as the frontend AuthResponseData.user shape.
 */
export function presentAuthUser(user: AuthUserSource): PublicAuthUser {
  const roleName = resolveRoleName(user.role);
  const company =
    user.organizer?.organizationName ??
    user.executionCompany?.companyName ??
    undefined;
  const city = user.customer?.city ?? undefined;
  const interests = readInterests(user.customer?.preferencesJson);

  const presented: PublicAuthUser = {
    id: String(user.id),
    name: user.name,
    email: user.email,
    avatar: "",
    role: ROLE_TO_PUBLIC[roleName],
    interests,
    notificationsEnabled: true,
    emailUpdates: true,
    smsTickets: false,
    twoFactorEnabled: false,
    joinedDate: (user.createdAt ?? new Date()).toISOString(),
  };

  if (user.phone) presented.phone = user.phone;
  if (company) presented.company = company;
  if (city) presented.city = city;

  return presented;
}

/**
 * Dual token fields: `token` matches the frontend contract; `accessToken` remains
 * for internal scripts/demo clients during the transition window.
 */
export function presentAuthTokens(accessToken: string): {
  token: string;
  accessToken: string;
} {
  return {
    token: accessToken,
    accessToken,
  };
}
