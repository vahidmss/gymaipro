export function dailyWorkoutItems(sessions: any): Array<{ exerciseId: number; repsDone: number; weightUsed: number; seconds: number }> {
  const items = [];
  const visit = (entry: any) => {
    if (!entry || typeof entry !== 'object') return;
    if (Array.isArray(entry.exercises)) { entry.exercises.forEach(visit); return; }
    const exerciseId = Number(entry.exercise_id);
    if (!Number.isInteger(exerciseId) || exerciseId <= 0 || !Array.isArray(entry.sets)) return;
    for (const set of entry.sets) {
      const repsDone = Number(set.reps) || 0, seconds = Number(set.seconds) || 0, weightUsed = Number(set.weight) || 0;
      if (repsDone <= 0 && seconds <= 0) continue;
      if (repsDone > 10000 || seconds > 86400 || weightUsed < 0 || weightUsed > 10000) continue;
      items.push({ exerciseId, repsDone, seconds, weightUsed });
    }
  };
  if (Array.isArray(sessions)) sessions.forEach(visit);
  return items;
}
