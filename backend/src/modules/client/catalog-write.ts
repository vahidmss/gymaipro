import {
  BadRequestException,
  Body,
  Controller,
  Delete,
  ForbiddenException,
  Injectable,
  NotFoundException,
  Param,
  Post,
  Query,
  UseGuards,
} from "@nestjs/common";
import { CurrentUser } from "../../common/decorators/current-user.decorator";
import { JwtAuthGuard } from "../../common/guards/jwt-auth.guard";
import { FinanceService } from "../finance/finance.service";
import { integer, object, text } from "../finance/finance.rules";

export function customCatalogId(id: string) {
  const value = Number.parseInt(id.replace(/-/g, "").slice(0, 8), 16);
  return !Number.isFinite(value) || value === 0
    ? 999999999
    : value > 2147483647
      ? 1000000000 + (value % 1000000000)
      : value;
}
@Injectable()
export class CatalogWriteService {
  constructor(private finance: FinanceService) {}
  async upsert(actor: string, body: any) {
    const batch = Array.isArray(body) ? body : [body];
    if (
      !batch.length ||
      batch.length > 100 ||
      JSON.stringify(batch).length > 500000
    )
      throw new BadRequestException("حجم همگام‌سازی نامعتبر است");
    const rows = await this.finance.store.transaction(async (tx) => {
      const user = await this.finance.store.user(tx, actor);
      if (!["ADMIN", "TRAINER"].includes(user.role))
        throw new ForbiddenException();
      const result: any[] = [];
      for (const input of batch) {
        const b = object(input);
        let id = integer(b.id, "شناسه تمرین", 1, 2147483647);
        let isCustom = false;
        if (b.source_custom_id) {
          const source = await tx.clientDocument.findFirst({
            where: {
              id: b.source_custom_id,
              kind: "custom_exercises",
              userId: actor,
            },
          });
          const sourceData = object(source?.data);
          if (
            !source ||
            sourceData.is_public !== true ||
            (user.role !== "ADMIN" && sourceData.approved !== true)
          )
            throw new ForbiddenException(
              "تمرین عمومی تاییدشده متعلق به این حساب یافت نشد",
            );
          id = customCatalogId(source.id);
          isCustom = true;
        } else if (user.role !== "ADMIN")
          throw new ForbiddenException(
            "همگام‌سازی کاتالوگ فقط برای مدیر مجاز است",
          );
        const old = await tx.exercise.findUnique({ where: { id } });
        if (
          old &&
          (isCustom
            ? !old.isCustom ||
              old.createdById !== actor ||
              object(old.catalogData).source_custom_id !== b.source_custom_id
            : old.isCustom)
        )
          throw new BadRequestException("شناسه تمرین با منبع دیگری تداخل دارد");
        const strings = [
          "content",
          "main_muscle",
          "difficulty",
          "equipment",
          "exercise_type",
          "target_area",
          "movement_pattern",
          "image_url",
          "video_url",
          "short_description",
          "detailed_description",
        ];
        for (const field of strings)
          if (b[field] != null && typeof b[field] !== "string")
            throw new BadRequestException(field);
        if (
          b.secondary_muscles != null &&
          typeof b.secondary_muscles !== "string" &&
          !Array.isArray(b.secondary_muscles)
        )
          throw new BadRequestException("عضلات فرعی نامعتبرند");
        const name = text(b.name || b.title, "نام تمرین", 300);
        const muscle = text(
          b.main_muscle || old?.mainMuscle || "عمومی",
          "عضله",
          150,
        );
        const numeric = (v: unknown, label: string, max: number) => {
          if (v == null) return undefined;
          if (typeof v !== "number" || !Number.isFinite(v) || v < 0 || v > max)
            throw new BadRequestException(label);
          return v;
        };
        const sourceData = {
          ...object(old?.catalogData),
          ...b,
          id,
          is_deleted: false,
        };
        const data = {
          name,
          mainMuscle: muscle,
          isCustom,
          createdById: isCustom ? actor : old?.createdById || null,
          difficulty: b.difficulty || old?.difficulty || "مبتدی",
          equipment: b.equipment ?? old?.equipment,
          exerciseType: b.exercise_type ?? old?.exerciseType,
          targetArea: b.target_area ?? old?.targetArea,
          movementPattern: b.movement_pattern ?? old?.movementPattern,
          imageUrl: b.image_url ?? old?.imageUrl,
          videoUrl: b.video_url ?? old?.videoUrl,
          detailedDescription:
            b.detailed_description ?? b.content ?? old?.detailedDescription,
          shortDescription: b.short_description ?? old?.shortDescription,
          secondaryMuscles: Array.isArray(b.secondary_muscles)
            ? b.secondary_muscles.map(String).join(", ")
            : (b.secondary_muscles ?? old?.secondaryMuscles),
          met: numeric(b.met, "MET", 100),
          caloriesPer1000kg: numeric(b.calories_per_1000kg, "انرژی", 10000),
          ...(b.muscle_targets_json
            ? { muscleTargets: b.muscle_targets_json }
            : {}),
          ...(b.tips ? { tips: b.tips } : {}),
          catalogData: sourceData,
        };
        const row = await tx.exercise.upsert({
          where: { id },
          create: { id, ...data },
          update: data,
        });
        await this.finance.store.audit(
          tx,
          actor,
          actor,
          "catalog_exercise_saved",
          String(id),
          { custom: isCustom },
        );
        result.push({ ...sourceData, id: row.id });
      }
      return result;
    }, "catalog");
    return Array.isArray(body) ? rows : rows[0];
  }
  async remove(actor: string, id: number) {
    integer(id, "شناسه تمرین", 1, 2147483647);
    return this.finance.store.transaction(async (tx) => {
      const user = await this.finance.store.user(tx, actor);
      const row = await tx.exercise.findUnique({ where: { id } });
      if (!row) throw new NotFoundException();
      if (user.role !== "ADMIN" && (!row.isCustom || row.createdById !== actor))
        throw new ForbiddenException();
      await tx.exercise.update({
        where: { id },
        data: { catalogData: { ...object(row.catalogData), is_deleted: true } },
      });
      await this.finance.store.audit(
        tx,
        actor,
        actor,
        "catalog_exercise_archived",
        String(id),
      );
      return { id }; // Retain historical program/log foreign keys.
    }, "catalog");
  }
}
@Controller("client/exercises")
@UseGuards(JwtAuthGuard)
export class CatalogWriteController {
  constructor(private service: CatalogWriteService) {}
  @Post() save(@CurrentUser("id") actor: string, @Body() body: any) {
    return this.service.upsert(actor, body);
  }
  @Delete(":id") remove(
    @CurrentUser("id") actor: string,
    @Param("id") id: string,
  ) {
    return this.service.remove(actor, Number(id));
  }
  @Delete() removeQuery(
    @CurrentUser("id") actor: string,
    @Query("id") id: string,
  ) {
    return this.service.remove(actor, Number(id));
  }
}
