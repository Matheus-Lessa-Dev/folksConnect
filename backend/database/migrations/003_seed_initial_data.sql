-- Adicionar colunas adicionais para armazenar detalhes da tarefa no modelo do frontend
ALTER TABLE tarefas ADD COLUMN IF NOT EXISTS titulo VARCHAR(255) NOT NULL DEFAULT '';
ALTER TABLE tarefas ADD COLUMN IF NOT EXISTS status VARCHAR(50) NOT NULL DEFAULT 'a_fazer';
ALTER TABLE tarefas ADD COLUMN IF NOT EXISTS prazo_final DATE;
ALTER TABLE tarefas ADD COLUMN IF NOT EXISTS empresa VARCHAR(100);
ALTER TABLE tarefas ADD COLUMN IF NOT EXISTS responsavel VARCHAR(100);
ALTER TABLE tarefas ADD COLUMN IF NOT EXISTS estagio INTEGER NOT NULL DEFAULT 0;

-- Inserir cargos padrão
INSERT INTO cargos (chave, nome)
VALUES
    ('ANALISTA', 'Analista'),
    ('GERENTE', 'Gerente'),
    ('ASSISTENTE', 'Assistente'),
    ('DIRETOR', 'Diretor')
ON CONFLICT (chave) DO NOTHING;

-- Inserir projetos padrão
INSERT INTO projetos (nome)
VALUES
    ('Recrutamento'),
    ('Triagem'),
    ('Consultoria'),
    ('Financeiro'),
    ('Mentoria')
ON CONFLICT DO NOTHING;

-- Inserir clientes padrão
INSERT INTO clientes (nome, cnpj, representante)
VALUES
    ('Faculdade Donaduzzi', '00000000000101', 'Representante A'),
    ('Meta', '00000000000102', 'Representante B'),
    ('Spotty', '00000000000103', 'Representante C')
ON CONFLICT (cnpj) DO NOTHING;

-- Inserir prioridades padrão
INSERT INTO prioridades (nome, valor)
VALUES
    ('Alta', 3),
    ('Média', 2),
    ('Baixa', 1)
ON CONFLICT DO NOTHING;

-- Inserir divulgações padrão
INSERT INTO divulgacoes (chave, nome)
VALUES
    ('LINKEDIN', 'LinkedIn'),
    ('INDICACAO', 'Indicação')
ON CONFLICT (chave) DO NOTHING;

-- Inserir usuários padrão (Senha BCrypt para '12345': $2a$10$e8R6.S4JvKk7H8x6Z8gDae/7w7I.oK1O/4kF/7a4E4U3k5E5G6/7O)
INSERT INTO usuarios (email, cargos_id_cargo, projetos_id_projeto, senha_hash)
VALUES
    ('joabe@gmail.com', 1, 1, '$2a$10$4zG8L8E7a8/J.E5K6Q7R8e9k0L1M2N3O4P5Q6R7S8T9U0V1W2X3Y4'),
    ('ana@example.com', 3, 1, '$2a$10$4zG8L8E7a8/J.E5K6Q7R8e9k0L1M2N3O4P5Q6R7S8T9U0V1W2X3Y4'),
    ('matheus@example.com', 2, 1, '$2a$10$4zG8L8E7a8/J.E5K6Q7R8e9k0L1M2N3O4P5Q6R7S8T9U0V1W2X3Y4'),
    ('eduarda@example.com', 1, 1, '$2a$10$4zG8L8E7a8/J.E5K6Q7R8e9k0L1M2N3O4P5Q6R7S8T9U0V1W2X3Y4'),
    ('joao@example.com', 4, 1, '$2a$10$4zG8L8E7a8/J.E5K6Q7R8e9k0L1M2N3O4P5Q6R7S8T9U0V1W2X3Y4')
ON CONFLICT (email) DO NOTHING;

-- Inserir tarefas iniciais de demonstração
INSERT INTO tarefas (titulo, id_cargo, id_usuario, prazo_inicial, prazo_final, empresa, responsavel, status, id_prioridade, id_projeto)
VALUES
    ('Triagem — Analista Financeiro Jr.', 1, 1, CURRENT_DATE, CURRENT_DATE + INTERVAL '2 days', 'Faculdade Donaduzzi', 'Joabe — Analista', 'a_fazer', 1, 1),
    ('Consultoria — Acompanhamento da equipe', 1, 4, CURRENT_DATE, CURRENT_DATE + INTERVAL '4 days', 'Spotty', 'Eduarda — Analista', 'em_andamento', 2, 3)
ON CONFLICT DO NOTHING;

-- Inserir vagas iniciais de demonstração
INSERT INTO vagas (cargo, perfil_deixado, prazo_inicial, prazo_final, id_divulgacao, clientes_id_cliente, usuarios_id_usuario, usuarios_cargos_id_cargo)
VALUES
    ('Analista Financeiro Jr.', 'Análise financeira e indicadores', CURRENT_DATE, CURRENT_DATE + INTERVAL '30 days', 1, 1, 1, 1),
    ('Desenvolvedor Sênior', 'Desenvolvimento e manutenção de sistemas', CURRENT_DATE, CURRENT_DATE + INTERVAL '30 days', 1, 2, 1, 1)
ON CONFLICT DO NOTHING;
