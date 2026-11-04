export function foodScale(food: any, amount: number, unit: string) {
  const meta = food.catalogData?.meta || {};
  let raw = meta.serving_units_json || meta.serving_units;
  if (typeof raw === 'string') { try { raw = JSON.parse(raw); } catch { raw = null; } }
  const units = Array.isArray(raw) ? raw : Array.isArray(raw?.units) ? raw.units : [];
  const entry = units.find(u => u.key === unit || u.label === unit);
  const serving = Number(meta.serving_size_grams) || food.servingSize || 100;
  let grams = amount;
  if (entry && Number(entry.grams) > 0) grams *= Number(entry.grams);
  else if (['piece', 'عدد'].includes(unit)) grams *= serving;
  else if (['tablespoon', 'قاشق غذاخوری'].includes(unit)) grams *= 15;
  else if (['teaspoon', 'قاشق چایخوری'].includes(unit)) grams *= 5;
  else if (['cup', 'لیوان', 'پیمانه'].includes(unit)) grams *= 150;
  const denominator = meta.nutrition_basis === 'per_serving' ? serving : 100;
  return grams / denominator;
}
