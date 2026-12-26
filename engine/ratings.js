export const freeThrow = (p) => 0.73 + (p.skill - 70) * 0.01
export const passProtection = (p) => (p?.specialty === 'Playmaker' ? 0.07 : 0)
export const contest = (p) => (p.specialty === 'Stopper' ? 0.045 : 0)
export const rebound = (p) => (p.height - 1.8) * 3 + (p.specialty === 'Rebounder' ? 0.46 : 0)
export function baseShot(p, d, arc) {
  const specialty = (p.specialty === 'Shooter' && arc) || (p.specialty === 'Slasher' && d < 3)
  return (arc ? 0.36 : d < 2.4 ? 0.72 : 0.48) + (p.skill - 70) * 0.005 + (specialty ? 0.056 : 0)
}
