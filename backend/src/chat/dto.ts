import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import { IsIn, IsOptional, IsString, Length } from 'class-validator';
import { MODOS } from '../ia/ia.service.js';
import type { Modo } from '../ia/ia.service.js';

const recortar = ({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value);

// Cuerpo de POST /api/chat. Al ser una clase, Swagger muestra el campo para escribir la pregunta
// y la API valida los datos igual que en el resto de rutas.
export class ChatDto {
  @ApiProperty({ example: '¿Cuál es el rango del cloro residual?', description: 'Pregunta para el asistente (máximo 500 caracteres).' })
  @Transform(recortar)
  @IsString({ message: 'Envíe un mensaje de máximo 500 caracteres' })
  @Length(1, 500, { message: 'Envíe un mensaje de máximo 500 caracteres' })
  mensaje: string;

  @ApiPropertyOptional({
    enum: [...MODOS],
    default: 'auto',
    example: 'auto',
    description: 'auto: nube y, si falla, el modelo local del servidor · nube: solo la nube · local: solo el modelo local.',
  })
  @IsOptional()
  @IsIn([...MODOS], { message: `El modo debe ser uno de: ${MODOS.join(', ')}` })
  modo?: Modo;

  @ApiPropertyOptional({
    example: 'app',
    default: 'app',
    description: 'Nombre de la conversación: cada sesión tiene su propio historial.',
  })
  @IsOptional()
  @IsString()
  sesion?: string;
}
