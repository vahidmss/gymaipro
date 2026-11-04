import { ClientModule } from '../client/client.module';
import { Module } from '@nestjs/common';
import { AdminController } from './admin.controller';
import { AdminService } from './admin.service';
import { FinanceModule } from '../finance/finance.module';
import { AdminDataService } from './admin-data.service';
import { AdminDataController } from './admin-data.controller';

@Module({
  imports: [ClientModule, FinanceModule],
  controllers: [AdminController, AdminDataController],
  providers: [AdminService, AdminDataService],
  exports: [AdminService],
})
export class AdminModule {}
