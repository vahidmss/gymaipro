import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  UseGuards,
  ForbiddenException,
  BadRequestException,
} from "@nestjs/common";
import { ApiBearerAuth, ApiTags } from "@nestjs/swagger";
import { Role } from "@prisma/client";
import { CurrentUser } from "../../common/decorators/current-user.decorator";
import { Roles } from "../../common/decorators/roles.decorator";
import { JwtAuthGuard } from "../../common/guards/jwt-auth.guard";
import { RolesGuard } from "../../common/guards/roles.guard";
import { FinanceService } from "./finance.service";
import { FinanceCatalog } from "./finance.catalog";
import { FinanceResources, subscriptionRow } from "./finance.resources";
import { integer, object } from "./finance.rules";
import { FinanceSessionGuard } from "./finance-session.guard";

@ApiTags("Finance")
@ApiBearerAuth()
@UseGuards(JwtAuthGuard, FinanceSessionGuard)
@Controller("finance")
export class FinanceController {
  constructor(
    private service: FinanceService,
    private resources: FinanceResources,
    private catalog: FinanceCatalog,
  ) {}
  @Post("quote") quote(@CurrentUser("id") user: string, @Body() body: any) {
    return this.service.quote(user, body);
  }
  @Post("checkout") checkout(
    @CurrentUser("id") user: string,
    @Body() body: any,
  ) {
    return this.service.checkout(user, body);
  }
  @Post("verify-track") async verifyTrack(
    @CurrentUser("id") user: string,
    @Body() body: any,
  ) {
    const row = await this.service.store.prisma.financeOrder.findFirst({
      where: { trackId: String(body.trackId || ""), userId: user },
    });
    if (!row) throw new BadRequestException("پرداخت یافت نشد");
    return this.service.verify(user, row.id, row.trackId!);
  }
  @Get("orders/:id") status(
    @CurrentUser("id") user: string,
    @Param("id") id: string,
  ) {
    return this.service.status(user, id);
  }
  @Post("orders/:id/verify") verify(
    @CurrentUser("id") user: string,
    @Param("id") id: string,
    @Body() body: any,
  ) {
    return this.service.verify(user, id, body.trackId);
  }
  @Post("orders/:id/cancel") cancel(
    @CurrentUser("id") user: string,
    @Param("id") id: string,
  ) {
    return this.service.cancel(user, id);
  }
  @UseGuards(RolesGuard)
  @Roles(Role.ADMIN)
  @Post("orders/:id/refund") refund(
    @CurrentUser("id") user: string,
    @Param("id") id: string,
    @Body() body: any,
  ) {
    return this.service.refund(user, id, body.reason);
  }
  @Post("subscriptions/start") async start(
    @CurrentUser("id") user: string,
    @Body() body: any,
  ) {
    return subscriptionRow(await this.service.startEntitlement(user, body));
  }
  @Post("subscriptions/:id/action") async subscriptionAction(
    @CurrentUser("id") user: string,
    @Param("id") id: string,
    @Body() body: any,
  ) {
    return subscriptionRow(
      await this.service.subscriptionAction(user, id, body),
    );
  }
  @Post("trainer-purchases/:id/deliver") deliver(
    @CurrentUser("id") user: string,
    @Param("id") id: string,
    @Body() body: any,
  ) {
    return this.service.deliver(user, id, body);
  }
  @Post("trainer-purchases/:id/action") purchaseAction(
    @CurrentUser("id") user: string,
    @Param("id") id: string,
    @Body() body: any,
  ) {
    return this.service.purchaseAction(user, id, body);
  }
  @UseGuards(RolesGuard)
  @Roles(Role.ADMIN)
  @Post("trainer-purchases/:id/escrow") escrow(
    @CurrentUser("id") user: string,
    @Param("id") id: string,
    @Body() body: any,
  ) {
    return this.service.escrowAction(user, id, body);
  }
  @Post("escrow/refresh") refreshEscrow(
    @CurrentUser("id") user: string,
    @Body() body: any,
  ) {
    return this.service.refreshEscrow(user, body.subscriptionId);
  }
  @UseGuards(RolesGuard)
  @Roles(Role.ADMIN)
  @Get("escrow/overview") escrowOverview(
    @CurrentUser("id") user: string,
    @Query() q: any,
  ) {
    return this.resources.escrowOverview(user, q);
  }
  @Get("earnings/:trainer") earnings(
    @CurrentUser("id") user: string,
    @Param("trainer") trainer: string,
  ) {
    return this.service.earnings(user, trainer);
  }
  @Post("earnings/transfer") transfer(
    @CurrentUser("id") user: string,
    @Body() body: any,
  ) {
    return this.service.transferEarnings(user, body);
  }
  @UseGuards(RolesGuard)
  @Roles(Role.ADMIN)
  @Post("earnings/:trainer/block") block(
    @CurrentUser("id") user: string,
    @Param("trainer") trainer: string,
    @Body() body: any,
  ) {
    return this.service.blockPayout(user, trainer, body);
  }
  @Post("payouts") payout(@CurrentUser("id") user: string, @Body() body: any) {
    return this.service.createPayout(user, body);
  }
  @UseGuards(RolesGuard)
  @Roles(Role.ADMIN)
  @Post("payouts/:id/action") payoutAction(
    @CurrentUser("id") user: string,
    @Param("id") id: string,
    @Body() body: any,
  ) {
    return this.service.payoutAction(user, id, body);
  }
  @Post("discounts/validate") discount(
    @CurrentUser("id") user: string,
    @Body() body: any,
  ) {
    return this.resources.validateDiscount(user, body);
  }
  @UseGuards(RolesGuard)
  @Roles(Role.ADMIN)
  @Post("wallet/:owner/adjust") walletAdmin(
    @CurrentUser("id") user: string,
    @Param("owner") owner: string,
    @Body() body: any,
  ) {
    return this.resources.walletAdmin(user, owner, body);
  }
  @Post("features/consume") consume(
    @CurrentUser("id") user: string,
    @Body() body: any,
  ) {
    return this.service.consumeFeature(user, body);
  }
  @UseGuards(RolesGuard)
  @Roles(Role.ADMIN)
  @Post("features/reset") async resetFeature(
    @CurrentUser("id") user: string,
    @Body() body: any,
  ) {
    await this.service.store.admin(user);
    if (
      !["progress_analysis", "workout_program_generation"].includes(
        body.feature,
      )
    )
      throw new BadRequestException();
    await this.service.store.transaction(async (tx) => {
      await this.service.store.admin(user, tx);
      await tx.featureUsage.updateMany({
        where: { userId: body.userId || user, feature: body.feature },
        data: { count: 0 },
      });
      await this.service.store.audit(
        tx,
        user,
        body.userId || user,
        "feature_reset",
        body.feature,
      );
    });
    return { success: true };
  }
  @Post("maintenance/expire-orders") async expireOrders(
    @CurrentUser("id") user: string,
  ) {
    await this.service.store.transaction(async (tx) => {
      await this.service.store.user(tx, user);
      await tx.financeOrder.updateMany({
        where: {
          userId: user,
          status: "pending",
          expiresAt: { lt: new Date() },
        },
        data: { status: "cancelled" },
      });
    });
    return { success: true };
  }
  @Get("features/status") async featureStatus(@CurrentUser("id") user: string) {
    const [subs, usages] = await Promise.all([
      this.resources.list(user, "subscriptions"),
      this.resources.list(user, "user_feature_usage"),
    ]);
    const active = subs.find(
      (r) => r.status === "active" && new Date(r.expiry_date) > new Date(),
    );
    const used =
      usages.find(
        (r) =>
          r.feature_name === "progress_analysis" && r.usage_type === "total",
      )?.usage_count || 0;
    return {
      active_subscription: active || null,
      has_pass:
        !!active && object(active.metadata).entitlement_started === true,
      can_generate: !!active,
      analysis_used: used,
      analysis_remaining: Math.max(0, 3 - used),
      token_balance:
        usages.find(
          (r) =>
            r.feature_name === "workout_program_generation" &&
            r.usage_type === "token_balance",
        )?.usage_count || 0,
    };
  }
  @Get("chat/status") async chatStatus(@CurrentUser("id") user: string) {
    await this.service.store.user(this.service.store.prisma, user);
    const usageType = `day:${new Date(Date.now() + 210 * 60000).toISOString().slice(0, 10)}`;
    const [usage, sub] = await Promise.all([
      this.service.store.prisma.featureUsage.findUnique({
        where: {
          userId_feature_usageType: {
            userId: user,
            feature: "coach_chat",
            usageType,
          },
        },
      }),
      this.service.store.prisma.financeSubscription.findFirst({
        where: {
          userId: user,
          status: "active",
          expiryDate: { gt: new Date() },
        },
      }),
    ]);
    return {
      used: usage?.count || 0,
      limit: 10,
      unlimited: !!sub && object(sub.metadata).entitlement_started === true,
    };
  }
  @Get("resources/:kind") list(
    @CurrentUser("id") user: string,
    @Param("kind") kind: string,
    @Query() q: any,
  ) {
    return this.resources.list(user, kind, q);
  }
  @Post("resources/:kind") async create(
    @CurrentUser("id") user: string,
    @Param("kind") kind: string,
    @Body() body: any,
  ) {
    if (kind === "discount_codes")
      return this.resources.saveDiscount(user, body);
    if (kind === "ai_coach_plan_prices" || kind === "commission_settings") {
      const r = await this.catalog.saveSetting(
        user,
        kind === "commission_settings" ? "commission" : "plan",
        body,
      );
      return {
        ...object(r.data),
        id: r.id,
        is_active: r.isActive,
        created_at: r.createdAt,
        updated_at: r.updatedAt,
      };
    }
    if (kind === "payout_requests")
      return this.service.createPayout(user, body);
    throw new ForbiddenException(
      "ایجاد رکورد مالی فقط از عملیات تأییدشده سرور مجاز است",
    );
  }
  @Patch("resources/:kind/:id") async update(
    @CurrentUser("id") user: string,
    @Param("kind") kind: string,
    @Param("id") id: string,
    @Body() body: any,
  ) {
    if (kind === "discount_codes")
      return this.resources.saveDiscount(user, body, id);
    if (kind === "ai_coach_plan_prices" || kind === "commission_settings") {
      const r = await this.catalog.saveSetting(
        user,
        kind === "commission_settings" ? "commission" : "plan",
        body,
        id,
      );
      return {
        ...object(r.data),
        id: r.id,
        is_active: r.isActive,
        created_at: r.createdAt,
        updated_at: r.updatedAt,
      };
    }
    if (kind === "subscriptions" && body.status === "cancelled")
      return subscriptionRow(
        await this.service.subscriptionAction(user, id, {
          action: "cancel",
          reason: body.cancellation_reason || body.reason || "لغو اشتراک",
        }),
      );
    if (kind === "subscriptions" && body.status === "expired") {
      const rows = await this.resources.list(user, kind, { id });
      if (rows.length !== 1 || new Date(rows[0].expiry_date) > new Date())
        throw new BadRequestException();
      return rows[0]; // Expiry is server-derived; clients never edit the clock.
    }
    throw new ForbiddenException("این تغییر مالی از سمت کلاینت مجاز نیست");
  }
  @UseGuards(RolesGuard)
  @Roles(Role.ADMIN)
  @Delete("resources/:kind/:id") async remove(
    @CurrentUser("id") user: string,
    @Param("kind") kind: string,
    @Param("id") id: string,
  ) {
    if (kind === "discount_codes")
      return this.resources.saveDiscount(user, { status: "inactive" }, id);
    throw new ForbiddenException("سوابق مالی حذف نمی‌شوند");
  }
}
