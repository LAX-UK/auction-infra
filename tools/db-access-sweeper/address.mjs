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

const OCTET = "(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])";
const RULE_IPV4 = new RegExp(`^(${OCTET}\\.){3}${OCTET}(\\/(3[0-2]|[12]?[0-9]))?$`);

/**
 * Rule side: true for an IPv4 address with an optional /0-32 prefix whose whole range is inside
 * 10/8, 172.16/12 or 192.168/16 (network address in the block and prefix no wider than the block). A firewall rule may be a private /20 or /24, so privacy is decided
 * by the network address (the prefix is applied to the address first). Stricter validation of a
 * configured standing address stays with isPrivateAddress (single host only).
 */
export function isPrivateRuleAddress(value) {
  const text = String(value).trim();
  if (!RULE_IPV4.test(text)) return false;
  const [addr, prefixText] = text.split("/");
  const prefix = prefixText === undefined ? 32 : Number(prefixText);
  const n = addr.split(".").reduce((acc, o) => acc * 256 + Number(o), 0);
  const mask = prefix === 0 ? 0 : (0xffffffff << (32 - prefix)) >>> 0;
  const network = (n & mask) >>> 0;
  const a = network >>> 24;
  const b = (network >>> 16) & 255;
  // The whole range must sit inside the private block, so the prefix may be no wider than the block's.
  if (a === 10) return prefix >= 8;
  if (a === 172 && b >= 16 && b <= 31) return prefix >= 12;
  if (a === 192 && b === 168) return prefix >= 16;
  return false;
}
