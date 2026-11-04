import { BadRequestException } from "@nestjs/common";
import { createHash } from "node:crypto";

export const MAX_RIAL = 1_000_000_000;
export const DAY_MS = 86_400_000;
export const PAID_ORDER_STATES = ["completed", "refunded"];
export function integer(
  value: unknown,
  label: string,
  min = 0,
  max = MAX_RIAL,
): number {
  if (
    typeof value !== "number" ||
    !Number.isSafeInteger(value) ||
    value < min ||
    value > max
  ) {
    throw new BadRequestException(`مقدار ${label} نامعتبر است`);
  }
  return value;
}
export function text(
  value: unknown,
  label: string,
  max = 160,
  min = 1,
): string {
  if (
    typeof value !== "string" ||
    value.trim().length < min ||
    value.trim().length > max
  ) {
    throw new BadRequestException(`مقدار ${label} نامعتبر است`);
  }
  return value.trim();
}
export function object(value: unknown): Record<string, any> {
  if (!value || typeof value !== "object" || Array.isArray(value)) return {};
  return value as Record<string, any>;
}
// All arithmetic is performed in integer rials, even for the legacy toman ledger.
export function walletRials(tomans: number): number {
  if (
    !Number.isFinite(tomans) ||
    tomans < 0 ||
    Math.abs(tomans * 10 - Math.round(tomans * 10)) > 0.00001
  ) {
    throw new BadRequestException("موجودی ثبت‌شده نیاز به بررسی مدیر دارد");
  }
  return integer(Math.round(tomans * 10), "موجودی");
}
export function addDays(date: Date, days: number) {
  return new Date(date.getTime() + days * DAY_MS);
}
export function splitAmount(rials: number, percent: number) {
  integer(rials, "مبلغ");
  if (!Number.isFinite(percent) || percent < 0 || percent > 100)
    throw new BadRequestException("درصد کمیسیون نامعتبر است");
  const commission = Math.round((rials * percent) / 100);
  return { commission, trainer: rials - commission };
}
export function discountAmount(original: number, discount: any): number {
  integer(original, "مبلغ");
  const value = Number(discount.value);
  if (
    !Number.isFinite(value) ||
    value <= 0 ||
    !["percentage", "fixed"].includes(discount.type) ||
    (discount.type === "percentage" && value > 100)
  ) {
    throw new BadRequestException("تنظیمات کد تخفیف نامعتبر است");
  }
  const raw =
    discount.type === "percentage"
      ? Math.floor((original * value) / 100)
      : integer(value, "تخفیف");
  return Math.max(
    0,
    Math.min(original, raw, discount.maxDiscountRial ?? original),
  );
}
export function cart(body: Record<string, any>) {
  const kind = text(body.kind, "نوع سفارش", 40);
  if (
    ![
      "COACH_PLAN",
      "TRAINER_SERVICE",
      "PROGRAM_RENEWAL",
      "WALLET_TOPUP",
    ].includes(kind)
  )
    throw new BadRequestException("نوع سفارش نامعتبر است");
  const paymentMethod = body.paymentMethod || "wallet";
  if (
    !["wallet", "direct"].includes(paymentMethod) ||
    (kind === "WALLET_TOPUP" && paymentMethod !== "direct")
  )
    throw new BadRequestException("روش پرداخت نامعتبر است");
  const result = {
    kind,
    paymentMethod,
    sku: body.sku == null ? null : text(body.sku, "پلن", 80),
    trainerId: body.trainerId == null ? null : text(body.trainerId, "مربی", 80),
    serviceType:
      body.serviceType == null ? null : text(body.serviceType, "خدمت", 30),
    programId:
      body.programId == null ? null : text(body.programId, "برنامه", 80),
    amountRial:
      kind === "WALLET_TOPUP"
        ? integer(body.amountRial, "مبلغ شارژ", 10000, 100_000_000)
        : null,
    discountCode: body.discountCode
      ? text(body.discountCode, "کد تخفیف", 64).toUpperCase()
      : null,
  };
  if (kind === "WALLET_TOPUP" && result.discountCode)
    throw new BadRequestException("شارژ کیف پول تخفیف ندارد");
  return result;
}
export function cartHash(value: ReturnType<typeof cart>) {
  return createHash("sha256").update(JSON.stringify(value)).digest("hex");
}

/** Push filtering and paging before the database limit, including old records. */
export function databasePage(
  q: Record<string, string>,
  fields: Record<string, string>,
) {
  const where: Record<string, any> = {};
  const dates = new Set([
    "createdAt",
    "updatedAt",
    "expiryDate",
    "fulfilledAt",
  ]);
  const value = (field: string, input: string) => {
    if (input === "null") return null;
    if (["amountRial", "priceRial"].includes(field))
      return integer(Number(input), "مبلغ");
    if (dates.has(field)) {
      const date = new Date(input);
      if (!Number.isFinite(date.getTime()))
        throw new BadRequestException("تاریخ نامعتبر است");
      return date;
    }
    if (field === "isActive") {
      if (!["true", "false"].includes(input))
        throw new BadRequestException("فیلتر نامعتبر است");
      return input === "true";
    }
    return input;
  };
  for (const [alias, field] of Object.entries(fields)) {
    if (q[alias] !== undefined) where[field] = value(field, q[alias]);
    if (q[alias + "_in"]) {
      let values: unknown;
      try {
        values = JSON.parse(q[alias + "_in"]);
      } catch {
        throw new BadRequestException("فیلتر نامعتبر است");
      }
      if (!Array.isArray(values) || values.length > 100)
        throw new BadRequestException("فیلتر نامعتبر است");
      where[field] = { in: values.map((v) => value(field, String(v))) };
    }
    for (const op of ["gte", "lte", "gt", "lt", "neq"])
      if (q[alias + "_" + op]) {
        const previous = where[field];
        if (
          previous !== undefined &&
          (typeof previous !== "object" ||
            previous === null ||
            previous instanceof Date)
        )
          throw new BadRequestException("فیلترهای متداخل");
        where[field] = {
          ...previous,
          [op === "neq" ? "not" : op]: value(field, q[alias + "_" + op]),
        };
      }
  }
  const by = q.orderBy || "created_at";
  if (!fields[by]) throw new BadRequestException("مرتب‌سازی نامعتبر است");
  const limit =
    q.limit == null ? 100 : integer(Number(q.limit), "تعداد", 1, 1000);
  const offset =
    q.offset == null ? 0 : integer(Number(q.offset), "صفحه", 0, 10_000_000);
  return {
    where,
    orderBy: [
      { [fields[by]]: q.orderDir === "asc" ? "asc" : "desc" },
      { id: "asc" },
    ],
    take: limit,
    skip: offset,
  };
}
export function pageRows<T extends Record<string, any>>(
  rows: T[],
  q: Record<string, string>,
  permitted: string[] = [],
) {
  let result = rows;
  for (const key of permitted) {
    if (q[key] !== undefined)
      result = result.filter((row) => String(row[key] ?? "null") === q[key]);
    if (q[key + "_in"]) {
      let values: unknown;
      try {
        values = JSON.parse(q[key + "_in"]);
      } catch {
        throw new BadRequestException("فیلتر نامعتبر است");
      }
      if (!Array.isArray(values) || values.length > 100)
        throw new BadRequestException("فیلتر نامعتبر است");
      result = result.filter((row) =>
        (values as unknown[]).map(String).includes(String(row[key])),
      );
    }
    if (q[key + "_gte"])
      result = result.filter(
        (row) => String(row[key] ?? "") >= q[key + "_gte"],
      );
    if (q[key + "_lte"])
      result = result.filter(
        (row) => String(row[key] ?? "") <= q[key + "_lte"],
      );
  }
  if (
    q.orderBy &&
    ![
      "created_at",
      "updated_at",
      "amount",
      "expiry_date",
      "purchase_date",
      ...permitted,
    ].includes(q.orderBy)
  )
    throw new BadRequestException("مرتب‌سازی نامعتبر است");
  const by = q.orderBy || "created_at";
  result = [...result].sort(
    (a, b) =>
      (a[by] < b[by] ? -1 : a[by] > b[by] ? 1 : 0) *
      (q.orderDir === "asc" ? 1 : -1),
  );
  const limit = Math.min(1000, Math.max(1, Number(q.limit) || 100));
  const offset = Math.max(0, Number(q.offset) || 0);
  return result.slice(offset, offset + limit);
}
