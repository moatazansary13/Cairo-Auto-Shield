// Reject missing values and legacy map placeholders before writing Firestore.
export function validPoint(lat, lng) {
  return Number.isFinite(lat) && Number.isFinite(lng) &&
    Math.abs(lat) <= 90 && Math.abs(lng) <= 180 &&
    !(lng === 0 && (lat === 20 || lat === 0));
}
