/** Return the canonical account identifier used for sign-in, or undefined for an invalid address. */
export function accountEmail(value: unknown): string | undefined {
  const email = typeof value === 'string' ? value.trim().toLowerCase() : ''
  if (email.length <= 254 && /^[^\s@<>(),;:"\\]+@[^\s@<>(),;:"\\]+\.[^\s@<>(),;:"\\]+$/.test(email)) {
    return email
  }
}
