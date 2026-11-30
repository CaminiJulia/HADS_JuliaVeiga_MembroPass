-- MembroPass — migração de 30/11/2026: excluir membros e operadores.
-- Para bancos criados antes desta data (ex.: Supabase). Cole no SQL Editor e
-- clique em Run. Pode rodar mais de uma vez sem problema.

-- Novas ações registradas no histórico (auditoria).
ALTER TYPE acao_auditoria ADD VALUE IF NOT EXISTS 'EXCLUSAO_MEMBRO';
ALTER TYPE acao_auditoria ADD VALUE IF NOT EXISTS 'EXCLUSAO_OPERADOR';

-- Excluir um operador não apaga as leituras que ele fez: o campo fica vazio.
ALTER TABLE checkin ALTER COLUMN operador_id DROP NOT NULL;
ALTER TABLE checkin DROP CONSTRAINT IF EXISTS checkin_operador_id_fkey;
ALTER TABLE checkin ADD CONSTRAINT checkin_operador_id_fkey
    FOREIGN KEY (operador_id) REFERENCES operador (id) ON DELETE SET NULL;
