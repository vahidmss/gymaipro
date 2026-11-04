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
} from "@nestjs/common";
import { Role } from "@prisma/client";
import { CurrentUser } from "../../common/decorators/current-user.decorator";
import { Roles } from "../../common/decorators/roles.decorator";
import { JwtAuthGuard } from "../../common/guards/jwt-auth.guard";
import { RolesGuard } from "../../common/guards/roles.guard";
import { FinanceSessionGuard } from "../finance/finance-session.guard";
import { AdminDataService } from "./admin-data.service";

@Controller("admin")
@UseGuards(JwtAuthGuard, RolesGuard, FinanceSessionGuard)
@Roles(Role.ADMIN)
export class AdminDataController {
  constructor(private service: AdminDataService) {}
  @Get("overview") overview(@CurrentUser("id") actor: string) {
    return this.service.overview(actor);
  }
  @Get("conversations") conversations(
    @CurrentUser("id") actor: string,
    @Query() q: any,
  ) {
    return this.service.conversations(actor, q);
  }
  @Get("conversations/:id/messages") messages(
    @CurrentUser("id") actor: string,
    @Param("id") id: string,
    @Query() q: any,
  ) {
    return this.service.conversationMessages(actor, id, q);
  }
  @Delete("conversations/:id") archiveConversation(
    @CurrentUser("id") actor: string,
    @Param("id") id: string,
  ) {
    return this.service.archiveConversation(actor, id);
  }
  @Post("conversations/:id/warn") warn(
    @CurrentUser("id") actor: string,
    @Param("id") id: string,
    @Body() body: any,
  ) {
    return this.service.warnConversation(actor, id, body);
  }
  @Get("media") media(@CurrentUser("id") actor: string, @Query() q: any) {
    return this.service.publicMedia(actor, q);
  }
  @Get("users") users(@CurrentUser("id") actor: string, @Query() q: any) {
    return this.service.users(actor, q);
  }
  @Get("users/count") count(@CurrentUser("id") actor: string, @Query() q: any) {
    return this.service.userCount(actor, q);
  }
  @Get("users/:id") user(
    @CurrentUser("id") actor: string,
    @Param("id") id: string,
  ) {
    return this.service.user(actor, id);
  }
  @Patch("users/:id") updateUser(
    @CurrentUser("id") actor: string,
    @Param("id") id: string,
    @Body() body: any,
  ) {
    return this.service.changeUser(actor, id, body);
  }
  @Delete("users/:id") archiveUser(
    @CurrentUser("id") actor: string,
    @Param("id") id: string,
  ) {
    return this.service.archiveUser(actor, id);
  }
  @Get("workout-programs") workouts(
    @CurrentUser("id") actor: string,
    @Query() q: any,
  ) {
    return this.service.programs(actor, "workout", q);
  }
  @Get("meal-plans") meals(@CurrentUser("id") actor: string, @Query() q: any) {
    return this.service.programs(actor, "food", q);
  }
  @Delete("workout-programs/:id") archiveWorkout(
    @CurrentUser("id") actor: string,
    @Param("id") id: string,
  ) {
    return this.service.archiveProgram(actor, "workout", id);
  }
  @Delete("meal-plans/:id") archiveMeal(
    @CurrentUser("id") actor: string,
    @Param("id") id: string,
  ) {
    return this.service.archiveProgram(actor, "food", id);
  }
  @Get("trainer-relations") relations(
    @CurrentUser("id") actor: string,
    @Query() q: any,
  ) {
    return this.service.relations(actor, q);
  }
  @Patch("trainer-relations/:id") relation(
    @CurrentUser("id") actor: string,
    @Param("id") id: string,
    @Body() body: any,
  ) {
    return this.service.changeRelation(actor, id, body);
  }
  @Get("finance/report") report(
    @CurrentUser("id") actor: string,
    @Query() q: any,
  ) {
    return this.service.report(actor, q);
  }
  @Get("broadcasts") broadcasts(
    @CurrentUser("id") actor: string,
    @Query() q: any,
  ) {
    return this.service.broadcasts(actor, q);
  }
  @Post("broadcasts") broadcast(
    @CurrentUser("id") actor: string,
    @Body() body: any,
  ) {
    return this.service.broadcast(actor, body);
  }
  @Post("broadcasts/:id/process") process(
    @CurrentUser("id") actor: string,
    @Param("id") id: string,
  ) {
    return this.service.processBroadcast(actor, id);
  }
}
