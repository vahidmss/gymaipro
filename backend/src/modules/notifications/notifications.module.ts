import { Global, Module } from '@nestjs/common';
import { FcmPushService } from './fcm-push.service';
import { FunctionsController } from './functions.controller';
import { NotificationsController } from './notifications.controller';
import { NotificationsService } from './notifications.service';

@Global()
@Module({
  controllers: [NotificationsController, FunctionsController],
  providers: [NotificationsService, FcmPushService],
  exports: [NotificationsService, FcmPushService],
})
export class NotificationsModule {}
