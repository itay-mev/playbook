export const freeThrow = (p) => 0.73 + (p.skill - 70) * 0.01
export const runningSpeed = (p, scheme, comeback = 0) =>
  (scheme === 'space_and_pace' ? 7.8 : 6.65) + (p.team ? 0 : ((p.stamina ?? 0) + comeback) * 0.1)
export const passProtection = (p) => p?.specialty === 'Floor General' ? 0.05 : p?.specialty === 'Playmaker' ? 0.07 : 0
export const contest = (p) => p.specialty === 'Two-Way Wing' ? 0.028 : p.specialty === 'Stopper' ? 0.045 : 0
export const rebound = (p) => (p.height - 1.8) * 3 +
  (p.specialty === 'Stretch Big' ? 0.23 : p.specialty === 'Rebounder' ? 0.46 : 0)
export function baseShot(p, d, arc) {
  const specialty = (p.specialty === 'Shooter' && arc) || (p.specialty === 'Slasher' && d < 3)
  const hybrid = (arc && p.specialty === 'Stretch Big') || (d < 3 && p.specialty === 'Two-Way Wing') ||
    (!arc && d >= 3 && p.specialty === 'Floor General')
  return (arc ? 0.36 : d < 2.4 ? 0.72 : 0.48) + (p.skill - 70) * 0.005 + (specialty ? 0.056 : hybrid ? 0.032 : 0)
}
