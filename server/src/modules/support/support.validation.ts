export const issueTypes = ['missing_item', 'wrong_item', 'quality_issue', 'other'] as const;
export type SupportIssueType = typeof issueTypes[number];

export function validateSupportRequest(input: unknown): {
  orderId: string;
  issueType: SupportIssueType;
  message: string;
} | null {
  if (!input || typeof input !== 'object') return null;
  const body = input as Record<string, unknown>;
  const orderId = typeof body.orderId === 'string' ? body.orderId.trim() : '';
  const issueType = body.issueType;
  const message = typeof body.message === 'string' ? body.message.trim() : '';
  if (!orderId || orderId.length > 100 ||
      typeof issueType !== 'string' ||
      !issueTypes.includes(issueType as SupportIssueType) ||
      message.length < 10 || message.length > 1000) {
    return null;
  }
  return { orderId, issueType: issueType as SupportIssueType, message };
}
