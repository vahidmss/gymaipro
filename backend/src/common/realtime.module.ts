import { Global, Injectable, Module } from '@nestjs/common';
import { Server } from 'socket.io';

@Injectable()
export class RealtimeService {
  server?: Server;
  user(userId: string, event: string, data: unknown) { this.server?.to(`user_${userId}`).emit(event, data); }
  room(room: string, event: string, data: unknown) { this.server?.to(room).emit(event, data); }
}

@Global()
@Module({ providers: [RealtimeService], exports: [RealtimeService] })
export class RealtimeModule {}
