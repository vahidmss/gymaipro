export function foodScale(food: any, amount: number, unit: string) {
  const meta = food.catalogData?.meta || {};
  let raw = meta.serving_units_json || meta.serving_units;
  if (typeof raw === 'string') { try { raw = JSON.parse(raw); } catch { raw = null; } }
  const units = Array.isArray(raw) ? raw : Array.isArray(raw?.units) ? raw.units : [];
  const norm = (unit || 'گرم').trim();
  const entry = units.find((u: any) => u.key === norm || u.label === norm);
  const serving = Number(meta.serving_size_grams) || food.servingSize || 100;
  let grams = amount;
  if (entry && Number(entry.grams) > 0) grams *= Number(entry.grams);
  else if (['piece', 'عدد'].includes(norm)) grams *= serving;
  else if (['tablespoon', 'قاشق غذاخوری'].includes(norm)) grams *= 15;
  else if (['teaspoon', 'قاشق چایخوری'].includes(norm)) grams *= 5;
  else if (['cup', 'لیوان', 'پیمانه', 'پیمانه / لیوان'].includes(norm)) grams *= 150;
  else if (['glass', 'لیوان آب', 'لیوان شیر'].includes(norm)) grams *= 250;
  else if (['scoop', 'اسکوپ'].includes(norm)) grams *= 30;
  else if (['slice', 'برش'].includes(norm)) grams *= 30;
  else if (norm === 'palm_small') grams *= 85;
  else if (norm === 'palm_medium') grams *= 115;
  else if (norm === 'palm_large') grams *= 150;
  const denominator = meta.nutrition_basis === 'per_serving' ? serving : 100;
  return grams / denominator;
}
