import {onSchedule} from "firebase-functions/v2/scheduler";
import {getFirestore, Timestamp} from "firebase-admin/firestore";
import {creditsForProduct} from "./lib/products";
import {addOneMonth} from "./lib/entitlements";

/**
 * Runs daily. Tops up every active entitlement whose `creditsResetAt` has
 * passed back up to its plan's monthly allotment (NOT additive — an unused
 * balance doesn't roll over) and pushes `creditsResetAt` one month out.
 * This is what makes both monthly AND yearly plans refill monthly, anchored
 * to each subscriber's own purchase date instead of the calendar month.
 * Entitlements that lapsed (status != "active", set by validatePurchase /
 * the store webhooks) are left alone — no top-up until they resubscribe.
 */
export const resetMonthlyCredits = onSchedule(
  {schedule: "every day 03:00", region: "southamerica-east1"},
  async () => {
    const db = getFirestore();
    const now = Timestamp.now();

    const due = await db
      .collection("entitlements")
      .where("status", "==", "active")
      .where("creditsResetAt", "<=", now)
      .get();

    const batchSize = 400; // stay under Firestore's 500-write batch limit
    for (let i = 0; i < due.docs.length; i += batchSize) {
      const batch = db.batch();
      for (const doc of due.docs.slice(i, i + batchSize)) {
        const productId = doc.data().productId as string;
        batch.update(doc.ref, {
          creditsRemaining: creditsForProduct(productId),
          creditsResetAt: Timestamp.fromDate(addOneMonth(now.toDate())),
        });
      }
      await batch.commit();
    }
  }
);
