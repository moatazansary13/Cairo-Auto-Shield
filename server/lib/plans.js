export const PLANS = {
  basic: { id: 'basic', name: 'Basic', priceEgp: 3000 },
  standard: { id: 'standard', name: 'Standard', priceEgp: 6000 },
  premium: { id: 'premium', name: 'Premium', priceEgp: 10000 },
};

export function getPlan(planId) {
  return PLANS[planId] || null;
}
