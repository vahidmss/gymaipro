import { Module } from "@nestjs/common";
import { FinanceStore } from "./finance.store";
import { FinanceCatalog } from "./finance.catalog";
import { FinanceService } from "./finance.service";
import { FinanceResources } from "./finance.resources";
import { FinanceController } from "./finance.controller";
import { ZibalGateway } from "./zibal.gateway";

@Module({
  controllers: [FinanceController],
  providers: [
    FinanceStore,
    FinanceCatalog,
    FinanceService,
    FinanceResources,
    ZibalGateway,
  ],
  exports: [FinanceService, FinanceResources],
})
export class FinanceModule {}
