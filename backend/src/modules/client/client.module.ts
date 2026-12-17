import { AthleteHubController } from './athlete-hub.controller';
import { AthleteHubService } from './athlete-hub.service';
import { CommunityDataController } from './community-data.controller';
import { CommunityDataService } from './community-data.service';
import { TrainerDataController } from './trainer-data.controller';
import { TrainerDataService } from './trainer-data.service';
import { PersonalDataController } from './personal-data.controller';
import { PersonalDataService } from './personal-data.service';
import { Module } from '@nestjs/common';
import { ClientController } from './client.controller';
import { ClientService } from './client.service';
import { FinanceModule } from '../finance/finance.module';
import { CatalogWriteController, CatalogWriteService } from './catalog-write';
import { ReferralDataController, ReferralDataService } from './referrals';

@Module({
  imports: [FinanceModule],
  controllers: [
    ClientController,
    AthleteHubController,
    PersonalDataController,
    TrainerDataController,
    CommunityDataController,
    CatalogWriteController,
    ReferralDataController,
  ],
  providers: [
    ClientService,
    AthleteHubService,
    PersonalDataService,
    TrainerDataService,
    CommunityDataService,
    CatalogWriteService,
    ReferralDataService,
  ],
  exports: [TrainerDataService, ClientService, AthleteHubService],
})
export class ClientModule {}
