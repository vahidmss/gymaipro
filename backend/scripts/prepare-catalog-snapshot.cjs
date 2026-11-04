// Offline normalization of public WordPress downloads; preserves original IDs.
const fs = require('node:fs'), path = require('node:path');
const base = path.resolve(__dirname, '..');
const read = p => JSON.parse(fs.readFileSync(path.join(base, p), 'utf8'));
const pages = [1,2,3,4].map(p => read(`.local/exercises-page-${p}.download.json`));
const all = pages.flatMap(p => p.items);
if (all.length !== pages[0].total || new Set(all.map(i => i.id)).size !== all.length) throw Error('Incomplete exercise catalog');
const exercises = all.map(i => {
  const c = i.classification, m = i.metrics;
  return { id:i.id, name:i.name_app || i.title, slug:i.slug_decoded || decodeURIComponent(i.slug), aliases:(i.aliases || []).join(', '),
    mainMuscle:c.main_muscle, secondaryMuscles:(c.secondary_muscle_labels || []).join(', '), difficulty:c.difficulty_label,
    equipment:(c.equipment_labels || []).join(', '), exerciseType:c.exercise_type_label, movementPattern:c.movement_pattern,
    targetArea:c.target_area, shortDescription:i.description?.short, detailedDescription:i.description?.detailed,
    muscleTargets:i.muscle_targets, tips:i.tips || [], met:m.met, caloriesPer1000kg:m.calories_per_1000kg,
    imageUrl:i.media?.image_url || null, videoUrl:i.media?.video_url || null,
    catalogData:{ other_names:i.aliases, content:i.description?.detailed, body_engagement:c.body_engagement, ...m,
      exercise_extended_json:{ slug:i.slug_decoded, classification:c, programming:i.programming, instructions:i.instructions, safety:i.safety },
      source:{v3_id:i.id,v3_version:pages[0].version} } };
});
const foodItems = [1,2].flatMap(p => read(`.local/foods-page-${p}.download.json`));
const expected = Number(fs.readFileSync(path.join(base,'.local/foods-headers.txt'),'utf8').match(/^X-WP-Total:\s*(\d+)/im)?.[1]);
if (foodItems.length !== expected || new Set(foodItems.map(i=>i.id)).size !== expected) throw Error('Incomplete food catalog');
const bySlug = new Map(read('../lib/services/foods_bulk_meta.json').foods.map(i=>[i.slug,i]));
const foods = foodItems.map(i => {
  const slug=decodeURIComponent(i.slug), meta={...(bySlug.get(slug)||{}),...(i.meta||{})};
  const num=k=>{const v=Number(meta[k]||0);if(!Number.isFinite(v)||v<0)throw Error(`Invalid ${k}: ${i.id}`);return v;};
  return {id:i.id, slug, name:meta.name_app||i.title.rendered, category:meta.food_group||null,
    calories:num('calories'), protein:num('protein'), carbs:num('carbohydrates'), fat:num('fat'),
    servingSize:num('serving_size_grams')||100, servingUnit:meta.nutrition_basis==='per_100ml'?'ml':'g',
    imageUrl:i._embedded?.['wp:featuredmedia']?.[0]?.source_url||null,
    catalogData:{date:i.date,modified:i.modified,status:i.status,type:i.type,link:i.link,featured_media:i.featured_media,
      content:i.content,'food-categories':i['food-categories']||[],class_list:i.class_list||[],meta}};
});
fs.mkdirSync(path.join(base,'prisma/data'),{recursive:true});
for(const [name,source,items] of [['exercises','https://gymaipro.ir/wp-json/gymai/v3/exercises',exercises],['foods','https://gymaipro.ir/wp-json/wp/v2/foods',foods]])
  fs.writeFileSync(path.join(base,`prisma/data/${name}.json`),JSON.stringify({source,items},null,2)+'\n');
console.log(JSON.stringify({exercises:exercises.length,foods:foods.length}));
