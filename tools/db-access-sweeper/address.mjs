// Shared address helpers. No I/O.

export const IPV4 = /^((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])(\/32)?$/;

/** An address with and without "/32" is the same rule. The one place this is decided. */
export const normalizeAddress = (value) => String(value).trim().replace(/\/32$/, "");

/** True for a single IPv4 address (optionally "/32") in 10/8, 172.16/12 or 192.168/16. */
export function isPrivateAddress(value) {
  const text = String(value).trim();
  if (!IPV4.test(text)) return false;
  const [a, b] = normalizeAddress(text).split(".").map(Number);
  return a === 10 || (a === 172 && b >= 16 && b <= 31) || (a === 192 && b === 168);
}
