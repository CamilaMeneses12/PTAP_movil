import { Body, Controller, Get, HttpCode, Post, Query, Res } from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiOperation, ApiProduces, ApiQuery, ApiTags } from '@nestjs/swagger';
import type { Response } from 'express';
import { UsuarioActual } from '../usuarios/decoradores.js';
import type { Actor } from '../usuarios/decoradores.js';
import { ChatService } from './chat.service.js';
import { ChatDto } from './dto.js';

const nombreSesion = (s?: string) => String(s ?? 'app').slice(0, 60);

@ApiTags('chat')
@ApiBearerAuth()
@Controller('api/chat')
export class ChatController {
  constructor(private readonly chat: ChatService) {}

  @Get('historial')
  @ApiOperation({ summary: 'Mensajes anteriores de una conversación del usuario (los últimos 50)' })
  @ApiQuery({ name: 'sesion', required: false, example: 'app' })
  historial(@UsuarioActual() actor: Actor, @Query('sesion') sesion?: string) {
    return this.chat.historial(actor, nombreSesion(sesion));
  }

  // modo: 'auto' (nube y, si falla, el modelo local del servidor), 'nube' o 'local'.
  @Post()
  @HttpCode(200)
  @ApiOperation({
    summary: 'Pregunta al asistente',
    description:
      'Responde con texto plano enviado por partes (Swagger lo muestra completo al terminar). ' +
      'Los encabezados X-Proveedor y X-Modelo dicen qué modelo respondió. 503 si ningún modelo está disponible.',
  })
  @ApiProduces('text/plain')
  @ApiOkResponse({
    description: 'Respuesta del asistente en texto plano.',
    schema: { type: 'string', example: 'El cloro residual libre debe estar entre 0,3 y 2,0 mg/L…' },
    headers: {
      'X-Proveedor': { description: 'nube o local', schema: { type: 'string' } },
      'X-Modelo': { description: 'Modelo que respondió', schema: { type: 'string' } },
    },
  })
  async conversar(@UsuarioActual() actor: Actor, @Body() cuerpo: ChatDto, @Res() res: Response) {
    // Si ningún modelo responde, NestJS contesta 503 antes de enviar nada.
    const respuesta = await this.chat.responder(actor, nombreSesion(cuerpo.sesion), cuerpo.mensaje, cuerpo.modo ?? 'auto');
    // La app muestra qué modelo contestó.
    res.setHeader('X-Proveedor', respuesta.proveedor);
    res.setHeader('X-Modelo', respuesta.modelo);
    res.type('text/plain; charset=utf-8');
    // La respuesta se envía por partes: la app la muestra mientras se genera.
    try {
      for await (const parte of respuesta.partes) res.write(parte);
    } catch {
      res.write('\n[La respuesta se interrumpió]');
    }
    res.end();
  }
}
