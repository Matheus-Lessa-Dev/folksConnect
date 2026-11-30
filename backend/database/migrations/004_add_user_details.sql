ALTER TABLE usuarios ADD COLUMN IF NOT EXISTS nome VARCHAR(150) NOT NULL DEFAULT '';
ALTER TABLE usuarios ADD COLUMN IF NOT EXISTS role VARCHAR(60) NOT NULL DEFAULT 'Assistente';

-- Atualizar usuários iniciais com nomes e cargos padrão se ainda estiverem vazios
UPDATE usuarios SET nome = 'Ana Munaro', role = 'Assistente' WHERE email = 'ana@example.com' AND (nome = '' OR nome IS NULL);
UPDATE usuarios SET nome = 'Matheus Lessa', role = 'Gerente' WHERE email = 'matheus@example.com' AND (nome = '' OR nome IS NULL);
UPDATE usuarios SET nome = 'Eduarda Oliveira', role = 'Analista' WHERE email = 'eduarda@example.com' AND (nome = '' OR nome IS NULL);
UPDATE usuarios SET nome = 'João Francisco', role = 'Diretor' WHERE email = 'joao@example.com' AND (nome = '' OR nome IS NULL);
UPDATE usuarios SET nome = 'Joabe', role = 'Analista' WHERE email = 'joabe@gmail.com' AND (nome = '' OR nome IS NULL);
