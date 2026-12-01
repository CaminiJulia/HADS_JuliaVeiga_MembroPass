-- MembroPass — migração de 01/12/2026: o operador confere a pessoa.
-- Depois que o sistema aprova a carteirinha, o operador confere se a pessoa
-- é a da foto e libera ou recusa, com o motivo.
-- Para bancos criados antes desta data (ex.: Supabase). Cole no SQL Editor e
-- clique em Run. Pode rodar mais de uma vez sem problema.

-- Motivos de recusa escolhidos pelo operador.
ALTER TYPE motivo_recusa_checkin ADD VALUE IF NOT EXISTS 'PESSOA_DIFERENTE';
ALTER TYPE motivo_recusa_checkin ADD VALUE IF NOT EXISTS 'FOTO_INVALIDA';
ALTER TYPE motivo_recusa_checkin ADD VALUE IF NOT EXISTS 'CODIGO_INCORRETO';
ALTER TYPE motivo_recusa_checkin ADD VALUE IF NOT EXISTS 'OUTRO';

-- O que o operador escreveu quando recusa por "Outro motivo".
ALTER TABLE checkin ADD COLUMN IF NOT EXISTS observacao VARCHAR(200);
