/**
 * What can be bought. Prices come from Firestore, where the admin price page
 * writes them; the amounts here are used only while no price is configured.
 */
const LISTING_PLANS = {
  "1Day": {days: 1, name: "1 Day Listing", priceDoc: "1 day", fallback: 2900},
  "7Day": {days: 7, name: "7 Days Listing", priceDoc: "7 days", fallback: 14900},
  "15Day": {days: 15, name: "15 Days Listing", priceDoc: "15 days", fallback: 24900},
  "1Month": {days: 30, name: "30 Days Listing", priceDoc: "1 month", fallback: 39900},
};

const PREMIUM_PLANS = {
  express_hunt: {days: 7, name: "Express Hunt", fallback: 2900},
  prime_seeker: {days: 30, name: "Prime Seeker", fallback: 4900},
  precision_pro: {days: 30, name: "Precision Pro", fallback: 9900},
};

const PRICE_LIST = {
  room: "list_room",
  flatmate: "room_request",
  hostel: "list_hostelpg",
  service: "list_service",
};

const own = (object, key) => Object.prototype.hasOwnProperty.call(object, key) ? object[key] : null;

/**
 * @param {string} type room, flatmate, hostel, service or subscription
 * @param {string} planId
 * @return {?object} the plan, or null when this type cannot buy it
 */
function findPlan(type, planId) {
  if (type === "subscription") {
    const plan = own(PREMIUM_PLANS, planId);
    return plan && {...plan, pricePath: `plan_prices/${planId}`};
  }
  const list = own(PRICE_LIST, type);
  const plan = list && own(LISTING_PLANS, planId);
  return plan && {...plan, pricePath: `plan_prices/${list}/day_wise_prices/${plan.priceDoc}`};
}

/**
 * The same choice as the app: the discount only when it is lower.
 * @param {?object} data the price document, if there is one
 * @param {number} fallback paise
 * @return {?number} paise, or null when the configured price is not usable
 */
function priceInPaise(data, fallback) {
  if (!data) return fallback;
  const actual = Number(data.actual_price ?? data.amount ?? data.price);
  const discounted = Number(data.discounted_price);
  const useDiscount = Number.isFinite(discounted) && discounted > 0 &&
    (!Number.isFinite(actual) || discounted < actual);
  const price = useDiscount ? discounted : actual;
  return Number.isFinite(price) && price > 0 ? Math.round(price * 100) : null;
}

module.exports = {findPlan, priceInPaise};
