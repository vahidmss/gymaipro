import { ClientModule } from '../client/client.module';
import { Module } from '@nestjs/common';
import { TrainerConsoleService } from './trainer-console.service';
import { TrainersController } from './trainers.controller';
import { TrainersService } from './trainers.service';

@Module({
  imports: [ClientModule],
  controllers: [TrainersController],
  providers: [TrainersService, TrainerConsoleService],
  exports: [TrainersService, TrainerConsoleService],
})
export class TrainersModule {}
