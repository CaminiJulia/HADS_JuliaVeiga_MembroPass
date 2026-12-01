import { Transform } from 'class-transformer';
import {
  IsBoolean,
  IsIn,
  IsNotEmpty,
  IsString,
  Length,
  MaxLength,
  ValidateIf,
} from 'class-validator';
import { MOTIVOS_OPERADOR } from '../regras-checkin';
import type { MotivoRecusaOperador } from '../regras-checkin';

// O operador conferiu a pessoa com a foto e decide: libera ou recusa.
export class ConferirCheckinDto {
  // Devolvido pela leitura aprovada pelo sistema; vale poucos minutos.
  @IsString({ message: 'Leia a carteirinha de novo.' })
  @IsNotEmpty({ message: 'Leia a carteirinha de novo.' })
  @MaxLength(2000, { message: 'Leia a carteirinha de novo.' })
  conferencia!: string;

  @IsBoolean({ message: 'Informe se a entrada foi liberada.' })
  liberar!: boolean;

  @ValidateIf((dados: ConferirCheckinDto) => dados.liberar === false)
  @IsIn(MOTIVOS_OPERADOR, { message: 'Escolha o motivo da recusa.' })
  motivo?: MotivoRecusaOperador;

  // Detalhe da recusa; obrigatório em "Outro motivo".
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @ValidateIf(
    (dados: ConferirCheckinDto) =>
      dados.motivo === 'OUTRO' || dados.observacao !== undefined,
  )
  @Length(1, 200, {
    message: 'Descreva o motivo da recusa (até 200 caracteres).',
  })
  observacao?: string;
}
