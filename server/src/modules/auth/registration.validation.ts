export type RegistrationInput = {
  role: 'staff' | 'supplier';
  displayName: string;
  organizationName: string | null;
};

export function validateRegistration(body: unknown): RegistrationInput {
  if (!body || typeof body !== 'object' || Array.isArray(body)) throw new Error('Registration details are required');
  const input = body as Record<string, unknown>;
  if (Object.keys(input).some((key) => !['role', 'displayName', 'organizationName'].includes(key))) {
    throw new Error('Registration contains unsupported fields');
  }
  if (input.role !== 'staff' && input.role !== 'supplier') throw new Error('Registration is only available for staff and suppliers');
  if (typeof input.displayName !== 'string' || input.displayName.trim().length < 2 || input.displayName.trim().length > 100) {
    throw new Error('Name must contain between 2 and 100 characters');
  }
  let organizationName: string | null = null;
  if (input.role === 'supplier') {
    if (typeof input.organizationName !== 'string' || input.organizationName.trim().length < 2 || input.organizationName.trim().length > 150) {
      throw new Error('Supplier organization name must contain between 2 and 150 characters');
    }
    organizationName = input.organizationName.trim();
  } else if (input.organizationName != null && input.organizationName !== '') {
    throw new Error('Staff registration cannot specify a supplier organization');
  }
  return { role: input.role, displayName: input.displayName.trim(), organizationName };
}

export function verifiedPrimaryEmail(user: {
  primaryEmailAddressId: string | null;
  emailAddresses: Array<{ id: string; emailAddress: string; verification: { status: string } | null }>;
}): string | null {
  const email = user.emailAddresses.find((item) => item.id === user.primaryEmailAddressId);
  return email?.verification?.status === 'verified' ? email.emailAddress : null;
}
