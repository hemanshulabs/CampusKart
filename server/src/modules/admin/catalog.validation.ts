export type CatalogReviewAction = 'approve' | 'reject' | 'pause' | 'resume';

export type CatalogReviewTransition = {
  from: 'draft' | 'pending_review' | 'published' | 'paused';
  to: 'draft' | 'published' | 'paused';
  isAvailable: boolean;
};

export function catalogReviewTransition(
  status: CatalogReviewTransition['from'],
  action: CatalogReviewAction,
): CatalogReviewTransition | null {
  if (action === 'approve' && status === 'pending_review') {
    return { from: status, to: 'published', isAvailable: true };
  }
  if (action === 'reject' && status === 'pending_review') {
    return { from: status, to: 'draft', isAvailable: false };
  }
  if (action === 'pause' && status === 'published') {
    return { from: status, to: 'paused', isAvailable: false };
  }
  if (action === 'resume' && status === 'paused') {
    return { from: status, to: 'published', isAvailable: true };
  }
  return null;
}
