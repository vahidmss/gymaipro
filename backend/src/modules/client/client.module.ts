import { CommunityDataController } from './community-data.controller';
import { CommunityDataService } from './community-data.service';
import { TrainerDataController } from './trainer-data.controller';
import { TrainerDataService } from './trainer-data.service';
import { PersonalDataController } from './personal-data.controller';
import { PersonalDataService } from './personal-data.service';
import { Module } from '@nestjs/common';
import { ClientController } from './client.controller';
import { ClientService } from './client.service';

@Module({ controllers: [ClientController, PersonalDataController, TrainerDataController, CommunityDataController], providers: [ClientService, PersonalDataService, TrainerDataService, CommunityDataService], exports: [TrainerDataService] })
export class ClientModule {}
