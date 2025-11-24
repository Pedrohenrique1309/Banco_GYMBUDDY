-- #######################################################################
-- # 0. SETUP INICIAL E DROPS DE ROTINAS
-- #######################################################################
DROP DATABASE IF EXISTS db_gymbuddytcc;
CREATE DATABASE db_gymbuddytcc;
USE db_gymbuddytcc;

-- 0.1. DROPS DE ROTINAS E VIEWS

-- Funções
DROP FUNCTION IF EXISTS fn_classificar_imc;

-- Triggers
DELIMITER $$
DROP TRIGGER IF EXISTS trg_validar_email_user_insert$$
DROP TRIGGER IF EXISTS trg_validar_email_user_update$$
DROP TRIGGER IF EXISTS trg_novo_comentario$$
DROP TRIGGER IF EXISTS trg_comentario_removido$$
DROP TRIGGER IF EXISTS trg_notificar_novo_comentario$$
DROP TRIGGER IF EXISTS trg_notificar_curtida_publicacao$$
DROP TRIGGER IF EXISTS trg_notificar_curtida_comentario$$
DROP TRIGGER IF EXISTS trg_curtida_publicacao_adicionada$$
DROP TRIGGER IF EXISTS trg_curtida_publicacao_removida$$
DROP TRIGGER IF EXISTS trg_curtida_comentario_adicionada$$
DROP TRIGGER IF EXISTS trg_curtida_comentario_removida$$
DELIMITER ;

select * from tbl_exercicio;

-- Views
DROP VIEW IF EXISTS vw_feed_publicacoes;
DROP VIEW IF EXISTS vw_comentarios_publicacao;
DROP VIEW IF EXISTS vw_treinos_detalhados;
DROP VIEW IF EXISTS vw_perfil_publicacoes;
DROP VIEW IF EXISTS vw_notificacoes_detalhadas;


-- #######################################################################
-- # 1. DDL (CRIAÇÃO DE TABELAS)
-- #######################################################################


CREATE TABLE tbl_user (
	id INT PRIMARY KEY AUTO_INCREMENT,
	nome VARCHAR(150) NOT NULL,
	email VARCHAR(100) UNIQUE NOT NULL,
	senha VARCHAR(100) NOT NULL,
	peso DECIMAL(5, 2),
	altura DECIMAL(3, 2),
	imc DECIMAL(5, 2),
	nickname VARCHAR(150) NOT NULL,
	data_nascimento DATE,
	foto VARCHAR(255),
	descricao TEXT,
	localizacao TEXT,
	is_bloqueado BOOLEAN DEFAULT FALSE
);

CREATE TABLE tbl_exercicio (
	id INT PRIMARY KEY AUTO_INCREMENT,
	nome VARCHAR(45) NOT NULL,
	gif VARCHAR(255) NOT NULL,
	descricao TEXT NOT NULL,
	grupo_muscular VARCHAR(100) NOT NULL
);

CREATE TABLE tbl_treino (
	id INT PRIMARY KEY AUTO_INCREMENT,
	nome VARCHAR(45) NOT NULL,
	id_user INT NOT NULL,
	FOREIGN KEY (id_user) REFERENCES tbl_user(id) ON DELETE CASCADE
);

CREATE TABLE tbl_serie (
	id INT PRIMARY KEY AUTO_INCREMENT,
    id_exercicio INT NOT NULL,
	peso DECIMAL(5, 2) NOT NULL,
	repeticoes INT NOT NULL,
    
    FOREIGN KEY (id_exercicio) REFERENCES tbl_exercicio(id) ON DELETE CASCADE
);

CREATE TABLE tbl_publicacao (
	id INT PRIMARY KEY AUTO_INCREMENT,
	imagem VARCHAR(255) NOT NULL,
	descricao VARCHAR(300),
	data_publicacao DATETIME,
	localizacao VARCHAR(300),
	curtidas_count INT DEFAULT 0,
	comentarios_count INT DEFAULT 0,
	id_user INT NOT NULL,
	FOREIGN KEY (id_user) REFERENCES tbl_user(id) ON DELETE CASCADE
);


CREATE TABLE tbl_exercicio_treino (
	id INT PRIMARY KEY AUTO_INCREMENT,
	id_treino INT NOT NULL,
	id_exercicio INT NOT NULL,
	id_serie INT NOT NULL,
	
	UNIQUE KEY uk_exercicio_treino (id_treino, id_exercicio, id_serie), 
	FOREIGN KEY (id_treino) REFERENCES tbl_treino(id) ON DELETE CASCADE,
	FOREIGN KEY (id_exercicio) REFERENCES tbl_exercicio(id) ON DELETE CASCADE,
    FOREIGN KEY (id_serie) REFERENCES tbl_serie(id) ON DELETE CASCADE 
);

CREATE TABLE tbl_comentario (
	id INT PRIMARY KEY AUTO_INCREMENT,
	conteudo VARCHAR(500) NOT NULL,
	data_comentario DATETIME NOT NULL,
	id_publicacao INT NOT NULL,
	id_user INT NOT NULL,
	curtidas_count INT DEFAULT 0,
	FOREIGN KEY (id_publicacao) REFERENCES tbl_publicacao(id) ON DELETE CASCADE,
	FOREIGN KEY (id_user) REFERENCES tbl_user(id) ON DELETE CASCADE
);

CREATE TABLE tbl_curtida (
	id INT PRIMARY KEY AUTO_INCREMENT,
	id_publicacao INT NOT NULL,
	id_user INT NOT NULL,
	UNIQUE KEY uk_curtida (id_publicacao, id_user),
	FOREIGN KEY (id_publicacao) REFERENCES tbl_publicacao(id) ON DELETE CASCADE,
	FOREIGN KEY (id_user) REFERENCES tbl_user(id) ON DELETE CASCADE
);

CREATE TABLE tbl_curtida_comentario (
	id INT PRIMARY KEY AUTO_INCREMENT,
	id_comentario INT NOT NULL,
	id_user INT NOT NULL,
	UNIQUE KEY uk_curtida_comentario (id_comentario, id_user),
	FOREIGN KEY (id_comentario) REFERENCES tbl_comentario(id) ON DELETE CASCADE,
	FOREIGN KEY (id_user) REFERENCES tbl_user(id) ON DELETE CASCADE
);

CREATE TABLE tbl_notificacao (
	id INT PRIMARY KEY AUTO_INCREMENT,
	id_usuario_destino INT NOT NULL,
	id_usuario_origem INT NOT NULL,
	
	id_publicacao INT NULL,
	id_comentario INT NULL,
	id_curtida INT NULL,
	id_curtida_comentario INT NULL,
	
	tipo_notificacao VARCHAR(50) NOT NULL,
	data_criacao DATETIME NOT NULL,
	is_lida BOOLEAN DEFAULT FALSE,

	FOREIGN KEY (id_usuario_destino) REFERENCES tbl_user(id) ON DELETE CASCADE,
	FOREIGN KEY (id_usuario_origem) REFERENCES tbl_user(id) ON DELETE CASCADE,
	FOREIGN KEY (id_publicacao) REFERENCES tbl_publicacao(id) ON DELETE CASCADE,
	FOREIGN KEY (id_comentario) REFERENCES tbl_comentario(id) ON DELETE CASCADE,
	
	FOREIGN KEY (id_curtida) REFERENCES tbl_curtida(id) ON DELETE CASCADE,
	FOREIGN KEY (id_curtida_comentario) REFERENCES tbl_curtida_comentario(id) ON DELETE CASCADE
);

CREATE TABLE tbl_recuperacao_senha (
	id INT PRIMARY KEY AUTO_INCREMENT,
	id_user INT NOT NULL,
	token INT UNIQUE NOT NULL,
	data_criacao DATETIME NOT NULL,
	FOREIGN KEY (id_user) REFERENCES tbl_user(id) ON DELETE CASCADE,
	INDEX idx_token (token)
);
-- #######################################################################
-- # 2. FUNCTIONS (LÓGICA DE CÁLCULO REUTILIZÁVEL)
-- #######################################################################

DELIMITER $$
CREATE FUNCTION fn_classificar_imc(p_imc DECIMAL(5,2))
RETURNS VARCHAR(50)
DETERMINISTIC
BEGIN
    DECLARE classificacao VARCHAR(50);

    IF p_imc IS NULL THEN
        SET classificacao = 'Dados Insuficientes';
    ELSEIF p_imc < 18.5 THEN
        SET classificacao = 'Abaixo do Peso';
    ELSEIF p_imc >= 18.5 AND p_imc < 25.0 THEN
        SET classificacao = 'Peso Normal';
    ELSEIF p_imc >= 25.0 AND p_imc < 30.0 THEN
        SET classificacao = 'Sobrepeso';
    ELSE
        SET classificacao = 'Obesidade';
    END IF;

    RETURN classificacao;
END$$
DELIMITER ;


-- #######################################################################
-- # 3. TRIGGERS (LÓGICA AUTOMÁTICA)
-- #######################################################################

DELIMITER $$

-- 3.1. Validação de Email e Cálculo de IMC (tbl_user)
CREATE TRIGGER trg_validar_email_user_insert
BEFORE INSERT ON tbl_user
FOR EACH ROW
BEGIN
    IF (NEW.email NOT LIKE '%@%') OR (NEW.email NOT LIKE '%.%') THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Erro: O formato do e-mail é inválido.';
    END IF;

    IF NEW.peso IS NOT NULL AND NEW.altura IS NOT NULL AND NEW.altura > 0 THEN
        SET NEW.imc = NEW.peso / (NEW.altura * NEW.altura);
    ELSE
        SET NEW.imc = NULL;
    END IF;
END$$

CREATE TRIGGER trg_validar_email_user_update
BEFORE UPDATE ON tbl_user
FOR EACH ROW
BEGIN
    -- 1. VERIFICAÇÃO E ATUALIZAÇÃO DO IMC (MANTIDA)
    IF NEW.peso <> OLD.peso OR NEW.altura <> OLD.altura THEN
        IF NEW.peso IS NOT NULL AND NEW.altura IS NOT NULL AND NEW.altura > 0 THEN
            SET NEW.imc = NEW.peso / (NEW.altura * NEW.altura);
        ELSE
            SET NEW.imc = NULL;
        END IF;
    END IF;

    -- 2. VERIFICAÇÃO DE E-MAIL (CORRIGIDA)
    -- Se o novo email é diferente do antigo (OU seja, está sendo alterado)
    IF NEW.email <> OLD.email THEN
        -- **ADICIONADO:** Verifica se o NOVO e-mail é vazio/nulo.
        -- Se for, assumimos que o back-end o está enviando vazio e queremos manter o OLD.
        IF NEW.email IS NULL OR NEW.email = '' THEN
            SET NEW.email = OLD.email;
        ELSE 
            -- Se não é nulo/vazio, valida o formato
            IF (NEW.email NOT LIKE '%@%') OR (NEW.email NOT LIKE '%.%') THEN
                SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Erro: O formato do e-mail é inválido na atualização.';
            END IF;
        END IF;
    END IF;
END$$

-- 3.2. Contagem de Comentários (tbl_publicacao)
CREATE TRIGGER trg_novo_comentario
AFTER INSERT ON tbl_comentario
FOR EACH ROW
BEGIN
	UPDATE tbl_publicacao
	SET comentarios_count = comentarios_count + 1
	WHERE id = NEW.id_publicacao;
END$$

CREATE TRIGGER trg_comentario_removido
AFTER DELETE ON tbl_comentario
FOR EACH ROW
BEGIN
	UPDATE tbl_publicacao
	SET comentarios_count = comentarios_count - 1
	WHERE id = OLD.id_publicacao;
END$$

-- 3.3. Notificações
-- Notificação em caso de novo comentário
CREATE TRIGGER trg_notificar_novo_comentario
AFTER INSERT ON tbl_comentario
FOR EACH ROW
BEGIN
    DECLARE v_id_destino INT;

    SELECT id_user INTO v_id_destino
    FROM tbl_publicacao
    WHERE id = NEW.id_publicacao;

    IF v_id_destino <> NEW.id_user THEN
        INSERT INTO tbl_notificacao (
            id_usuario_destino, id_usuario_origem, id_publicacao, id_comentario, tipo_notificacao, data_criacao
        )
        VALUES (
            v_id_destino, NEW.id_user, NEW.id_publicacao, NEW.id, 'COMENTARIO', NOW()
        );
    END IF;
END$$

CREATE TRIGGER trg_notificar_curtida_publicacao
AFTER INSERT ON tbl_curtida
FOR EACH ROW
BEGIN
    DECLARE v_id_destino INT;

    SELECT id_user INTO v_id_destino
    FROM tbl_publicacao
    WHERE id = NEW.id_publicacao;

    IF v_id_destino <> NEW.id_user THEN
        INSERT INTO tbl_notificacao (
            id_usuario_destino, id_usuario_origem, id_publicacao, tipo_notificacao, data_criacao, id_curtida
        )
        VALUES (
            v_id_destino, NEW.id_user, NEW.id_publicacao, 'CURTIDA_PUBLICACAO', NOW(), NEW.id
        );
    END IF;
END$$

-- Notificar em curtida de comentário
CREATE TRIGGER trg_notificar_curtida_comentario
AFTER INSERT ON tbl_curtida_comentario
FOR EACH ROW
BEGIN
    DECLARE v_id_destino INT;
    DECLARE v_id_publicacao INT;

    SELECT id_user, id_publicacao INTO v_id_destino, v_id_publicacao
    FROM tbl_comentario
    WHERE id = NEW.id_comentario;

    IF v_id_destino <> NEW.id_user THEN
        INSERT INTO tbl_notificacao (
            id_usuario_destino, id_usuario_origem, id_publicacao, id_comentario, tipo_notificacao, data_criacao, id_curtida_comentario
        )
        VALUES (
            v_id_destino, NEW.id_user, v_id_publicacao, NEW.id_comentario, 'CURTIDA_COMENTARIO', NOW(), NEW.id
        );
    END IF;
END$$

-- 3.4. Contagem de Curtidas em Publicação (tbl_publicacao)
CREATE TRIGGER trg_curtida_publicacao_adicionada
AFTER INSERT ON tbl_curtida
FOR EACH ROW
BEGIN
	UPDATE tbl_publicacao 
	SET curtidas_count = curtidas_count + 1
	WHERE id = NEW.id_publicacao; 
END$$

-- 3.4. Contagem de Curtidas em Publicação (tbl_publicacao) - REMOÇÃO
CREATE TRIGGER trg_curtida_publicacao_removida
AFTER DELETE ON tbl_curtida
FOR EACH ROW
BEGIN
	UPDATE tbl_publicacao
	SET curtidas_count = curtidas_count - 1
	WHERE id = OLD.id_publicacao;
END$$

-- 3.5. Contagem de Curtidas em Comentário (tbl_comentario)
CREATE TRIGGER trg_curtida_comentario_adicionada
AFTER INSERT ON tbl_curtida_comentario
FOR EACH ROW
BEGIN
	UPDATE tbl_comentario
	SET curtidas_count = curtidas_count + 1
	WHERE id = NEW.id_comentario;
END$$

CREATE TRIGGER trg_curtida_comentario_removida
AFTER DELETE ON tbl_curtida_comentario
FOR EACH ROW
BEGIN
	UPDATE tbl_comentario
	SET curtidas_count = curtidas_count - 1
	WHERE id = OLD.id_comentario;
END$$

DELIMITER ;

-- #######################################################################
-- # 4. VIEWS (CONSULTAS SIMPLIFICADAS E OTIMIZADAS)
-- #######################################################################

-- A primeira View
CREATE VIEW vw_feed_publicacoes AS
SELECT
    p.id AS id_publicacao,
    p.descricao,
    p.imagem,
    p.data_publicacao,
    p.localizacao,
    p.curtidas_count,
    p.comentarios_count,
    u.id AS id_user,
    u.nome AS nome_usuario,
    u.foto AS foto_perfil
FROM
    tbl_publicacao p
JOIN
    tbl_user u ON p.id_user = u.id;

-- View para carregar os comentários de uma publicação específica
CREATE VIEW vw_comentarios_publicacao AS
SELECT
    c.id AS id_comentarios,
    c.id_publicacao,
    c.conteudo AS conteudo_comentario,
    c.data_comentario,
    c.curtidas_count,
    u.id AS id_user,
    u.nome AS nome_usuario,
    u.foto AS foto_perfil
FROM
    tbl_comentario c
JOIN
    tbl_user u ON c.id_user = u.id
ORDER BY
    c.data_comentario DESC;

CREATE VIEW vw_treinos_detalhados AS
	SELECT
	t.id AS id_treino,
	t.nome AS nome_treino,
	u.nome AS nome_usuario,
	e.nome AS nome_exercicio,
	e.grupo_muscular,
	s.peso AS peso_serie,
	s.repeticoes 
FROM
	tbl_treino t
JOIN
	tbl_user u ON t.id_user = u.id
LEFT JOIN
	tbl_exercicio_treino et ON t.id = et.id_treino
LEFT JOIN
	tbl_exercicio e ON et.id_exercicio = e.id 
LEFT JOIN
    tbl_serie s ON et.id_serie = s.id;
    

-- View para exibir o perfil completo do usuário e todas as suas publicações
CREATE VIEW vw_perfil_publicacoes AS
SELECT
    u.id AS id_user,
    u.nome AS nome_usuario,
    u.nickname,
    u.foto,
    u.descricao,
    u.data_nascimento,
    u.localizacao,
    u.imc,
    u.is_bloqueado,
    p.id AS id_publicacao,
    p.imagem AS foto_publicada,
    p.descricao AS descricao_publicacao,
    p.data_publicacao,
    p.curtidas_count,
    p.comentarios_count
FROM
    tbl_user u
LEFT JOIN
    tbl_publicacao p ON u.id = p.id_user
ORDER BY
    u.id, p.data_publicacao DESC;

-- View para as notificações
CREATE VIEW vw_notificacoes_detalhadas AS
SELECT
    n.id,
    n.id_usuario_destino,
    n.id_usuario_origem,
    u.nickname AS nickname_origem,
    n.tipo_notificacao,
    n.data_criacao,
    n.is_lida,
    n.id_publicacao,
    n.id_comentario,
    

CASE n.tipo_notificacao
    WHEN 'COMENTARIO' THEN CONCAT(u.nickname, ' comentou na sua publicação.')
    WHEN 'CURTIDA_PUBLICACAO' THEN CONCAT(u.nickname, ' curtiu sua publicação.')
    WHEN 'CURTIDA_COMENTARIO' THEN CONCAT(u.nickname, ' curtiu seu comentário.')
    ELSE 'Você tem uma nova notificação.'
END AS texto_notificacao
    
FROM
    tbl_notificacao n
JOIN
    tbl_user u ON n.id_usuario_origem = u.id
ORDER BY
    n.data_criacao DESC;

-- #######################################################################
-- # 5. DML (INSERÇÃO DE DADOS INICIAIS)
-- #######################################################################

-- 5.1. Usuários
INSERT INTO tbl_user (nome, email, senha, peso, altura, nickname, data_nascimento, foto)
VALUES
('João da Silva', 'joao.silva@email.com', 'senha123', 80.5, 1.80, 'joaozera', '1990-05-15', NULL),
('Maria Oliveira', 'maria.oliveria@email.com', 'senha456', 65.0, 1.65, 'maria_fit', '1995-08-22', NULL),
('Carlos Souza', 'carlos.souza@email.com', 'senha789', 95.0, 1.85, 'carlos_gym', '1985-11-10', NULL); 

-- 5.2. Publicações e Interações
INSERT INTO tbl_publicacao (
	id, id_user, imagem, descricao, data_publicacao
)
VALUES (
	1,
	1,
	'/img/treino_ana.jpg',
	'Treino de sábado concluído!',
	NOW()
);

-- Interação: Usuário 2 curte a Publicação 1 (Gera Notificação para o Usuário 1)
INSERT INTO tbl_curtida (id_publicacao, id_user)
VALUES (1, 2);

-- Interação: Usuário 3 curte a Publicação 1 (Gera Notificação para o Usuário 1)
INSERT INTO tbl_curtida (id_publicacao, id_user)
VALUES (1, 3);

-- Comentário 1: Usuário 2 comenta na Publicação 1 (Gera Notificação para o Usuário 1)
INSERT INTO tbl_comentario (id, conteudo, data_comentario, id_publicacao, id_user)
VALUES (
	1, 
	'Parabéns! Qual sua meta da semana?',
	NOW(),
	1,
	2 -- Autor do comentário: Usuário 2 (Maria)
);

-- Comentário 2: Usuário 3 comenta na Publicação 1 (Gera Notificação para o Usuário 1)
INSERT INTO tbl_comentario (id, conteudo, data_comentario, id_publicacao, id_user)
VALUES (
	2, 
	'Mandou bem, João! Ótimo exercício. Qual a série de bíceps que usou?',
	NOW(),
    1,
    2
);

-- Curtida em Comentário: Usuário 1 curte o Comentário 1 (Gera Notificação para o Usuário 2)
INSERT INTO tbl_curtida_comentario (id_comentario, id_user)
VALUES (1, 1);

-- Curtida em Comentário: Usuário 3 curte o Comentário 1 (Gera Notificação para o Usuário 2)
INSERT INTO tbl_curtida_comentario (id_comentario, id_user)
VALUES (1, 3);


-- 5.4. Dados de Recuperação de Senha (ID REMOVIDO DA INSERÇÃO)
INSERT INTO tbl_recuperacao_senha (id_user, token, data_criacao)
VALUES (
	3,
	123456,
	NOW()
);

INSERT INTO tbl_exercicio (nome, gif, descricao, grupo_muscular) VALUES
-- PEITO (9)
('Supino Reto (Barra)', 'https://static.exercisedb.dev/media/J6Dx1Mu.gif', '1. Deite-se no banco com os pés no chão. 2. Segure a barra com pegada um pouco mais larga que os ombros. 3. Retire a barra do suporte e posicione sobre o peito. 4. Desça controladamente até tocar o peito. 5. Empurre a barra para cima até estender completamente os braços. 6. Mantenha as escápulas retraídas durante todo movimento.', 'Peito'),
('Supino Inclinado (Barra)', 'https://static.exercisedb.dev/media/gx7s7uF.gif', '1. Ajuste o banco em inclinação de 30-45 graus. 2. Deite-se com os pés firmes no chão. 3. Segure a barra com pegada ligeiramente mais larga que os ombros. 4. Retire do suporte e posicione sobre a parte superior do peito. 5. Desça controladamente até a barra tocar o peito. 6. Empurre para cima focando na contração do peitoral superior.', 'Peito'),
('Supino Inclinado (Halteres)', 'https://static.exercisedb.dev/media/ns0SIbU.gif', '1. Posicione-se no banco inclinado com halteres nas mãos. 2. Inicie com os braços estendidos acima do peito. 3. Desça os halteres abrindo os braços lateralmente. 4. Desça até sentir alongamento no peito, cotovelos ligeiramente flexionados. 5. Contraia o peito e volte à posição inicial juntando os halteres. 6. Mantenha controle total do movimento.', 'Peito'),
('Supino Declinado (Barra)', 'https://static.exercisedb.dev/media/yB9SvIF.gif', '1. Ajuste o banco em declínio e prenda os pés. 2. Deite-se e segure a barra com pegada média. 3. Retire do suporte e posicione sobre a parte inferior do peito. 4. Desça controladamente até tocar o peito. 5. Empurre para cima contraindo a parte inferior do peitoral. 6. Mantenha sempre o controle da barra.', 'Peito'),
('Crucifixo Reto (Halteres)', 'https://static.exercisedb.dev/media/lJJ7Yq8.gif', '1. Deite-se no banco reto com halteres nas mãos. 2. Estenda os braços acima do peito, palmas se olhando. 3. Abra os braços lateralmente mantendo cotovelos levemente flexionados. 4. Desça até sentir alongamento no peito. 5. Contraia o peitoral e volte juntando os halteres acima do peito. 6. Movimento deve ser amplo e controlado.', 'Peito'),
('Crucifixo Inclinado (Halteres)', 'https://static.exercisedb.dev/media/drfGhTV.gif', '1. Ajuste banco em inclinação de 30-45 graus. 2. Deite-se com halteres estendidos acima do peito. 3. Abra os braços lateralmente mantendo leve flexão nos cotovelos. 4. Desça controladamente até sentir o alongamento. 5. Contraia o peitoral superior voltando à posição inicial. 6. Foque na contração da parte superior do peito.', 'Peito'),
('Crossover (Polia Alta)', 'https://static.exercisedb.dev/media/jCBOdh0.gif', '1. Posicione-se entre as polias altas. 2. Segure as manoplas com braços estendidos e ligeiramente para trás. 3. Dê um passo à frente para estabilizar. 4. Puxe os cabos para baixo e para frente, cruzando-os na frente do corpo. 5. Contraia o peito no final do movimento. 6. Volte controladamente à posição inicial.', 'Peito'),
('Flexão de Braço', 'https://static.exercisedb.dev/media/wigSg76.gif', '1. Posicione-se em prancha com mãos no chão, largura dos ombros. 2. Mantenha o corpo reto da cabeça aos calcanhares. 3. Desça o corpo flexionando os braços até o peito quase tocar o chão. 4. Empurre o corpo para cima estendendo completamente os braços. 5. Mantenha o core contraído durante todo movimento. 6. Respire inspirando na descida e expirando na subida.', 'Peito'),
('Mergulho (Peito)', 'https://static.exercisedb.dev/media/X6C6i5Y.gif', '1. Segure as barras paralelas com braços estendidos. 2. Incline o tronco ligeiramente para frente. 3. Desça o corpo flexionando os cotovelos até sentir alongamento no peito. 4. Empurre o corpo para cima contraindo peitoral e tríceps. 5. Mantenha a inclinação frontal para focar no peito. 6. Evite descer além da amplitude confortável.', 'Peito'),

-- COSTAS (13)
('Puxada Alta (Frente)', 'https://static.exercisedb.dev/media/qdRxqCj.gif', '1. Sente-se no equipamento e ajuste a almofada sobre as coxas. 2. Segure a barra com pegada pronada, mais larga que os ombros. 3. Mantenha o tronco ereto com ligeira inclinação para trás. 4. Puxe a barra até a parte superior do peito. 5. Contraia as escápulas e músculos das costas. 6. Retorne controladamente à posição inicial.', 'Costas'),
('Puxada Alta (Nuca)', 'https://static.exercisedb.dev/media/SpsOSXk.gif', '1. Sente-se e segure a barra com pegada larga. 2. Mantenha a cabeça ligeiramente inclinada para frente. 3. Puxe a barra por trás da cabeça até a nuca. 4. Contraia os músculos das costas no final do movimento. 5. Retorne lentamente controlando a carga. 6. CUIDADO: Execute apenas se tiver boa mobilidade no ombro.', 'Costas'),
('Puxada Alta (Supinada)', 'https://static.exercisedb.dev/media/xBYcQHj.gif', '1. Sente-se e segure a barra com pegada supinada (palmas para você). 2. Mãos na largura dos ombros ou ligeiramente mais próximas. 3. Mantenha o tronco ereto. 4. Puxe a barra até o peito superior contraindo costas e bíceps. 5. Aperte as escápulas no final do movimento. 6. Retorne controladamente resistindo à carga.', 'Costas'),
('Puxada Alta (Triângulo)', 'https://static.exercisedb.dev/media/pwt0pnM.gif', '1. Substitua a barra pelo pegador triangular. 2. Sente-se e segure o pegador com pegada neutra. 3. Mantenha o tronco ereto com leve inclinação. 4. Puxe o pegador até o peito contraindo os músculos das costas. 5. Foque em juntar as escápulas. 6. Volte controladamente sem perder tensão.', 'Costas'),
('Remada Curvada (Barra)', 'https://static.exercisedb.dev/media/eZyBC3j.gif', '1. Em pé, segure a barra com pegada pronada. 2. Flexione ligeiramente os joelhos e incline o tronco para frente. 3. Mantenha as costas retas e core contraído. 4. Puxe a barra em direção ao abdômen. 5. Contraia as escápulas e músculos das costas. 6. Desça controladamente mantendo a postura.', 'Costas'),
('Remada Curvada (Halteres)', 'https://static.exercisedb.dev/media/BJ0Hz5L.gif', '1. Segure um halter em cada mão com braços estendidos. 2. Incline o tronco mantendo joelhos ligeiramente flexionados. 3. Mantenha as costas retas e olhar para frente. 4. Puxe os halteres simultaneamente até a altura do abdômen. 5. Contraia fortemente os músculos das costas. 6. Desça controladamente sem perder a postura.', 'Costas'),
('Remada Unilateral (Serrote)', 'https://static.exercisedb.dev/media/C0MA9bC.gif', '1. Apoie joelho e mão do mesmo lado no banco. 2. Pé da perna de apoio no chão, tronco paralelo ao solo. 3. Segure o halter com o braço livre, totalmente estendido. 4. Puxe o halter lateralmente até a altura do quadril. 5. Contraia o músculo das costas e aperte a escápula. 6. Desça controladamente e repita do outro lado.', 'Costas'),
('Remada Sentada (Polia Baixa)', 'https://static.exercisedb.dev/media/fUBheHs.gif', '1. Sente-se com pés apoiados e joelhos ligeiramente flexionados. 2. Segure o pegador mantendo tronco ereto. 3. Inicie com braços estendidos à frente. 4. Puxe o pegador em direção ao abdômen. 5. Contraia as escápulas juntando-as. 6. Retorne estendendo os braços controladamente.', 'Costas'),
('Barra Fixa (Pronada)', 'https://static.exercisedb.dev/media/lBDjFxJ.gif', '1. Suspenda-se na barra com pegada pronada (palmas para frente). 2. Mãos ligeiramente mais largas que os ombros. 3. Inicie com braços totalmente estendidos. 4. Puxe o corpo para cima até o queixo passar da barra. 5. Contraia fortemente os músculos das costas. 6. Desça controladamente até extensão completa.', 'Costas'),
('Barra Fixa (Supinada)', 'https://static.exercisedb.dev/media/T2mxWqc.gif', '1. Segure a barra com pegada supinada (palmas para você). 2. Mãos na largura dos ombros. 3. Suspenda-se com braços estendidos. 4. Puxe o corpo contraindo costas e bíceps. 5. Suba até o queixo ultrapassar a barra. 6. Desça lentamente controlando o movimento.', 'Costas'),
('Pulldown (Braço Reto)', 'https://static.exercisedb.dev/media/x69MAlq.gif', '1. Em pé de frente para polia alta. 2. Segure a barra com pegada larga, braços estendidos. 3. Mantenha leve inclinação do tronco para frente. 4. Puxe a barra para baixo mantendo braços retos. 5. Contraia o grande dorsal e músculos das costas. 6. Retorne controladamente à posição inicial.', 'Costas'),
('Hiperextensão Lombar', 'https://static.exercisedb.dev/media/zhMwOwE.gif', '1. Posicione-se no equipamento com quadris apoiados. 2. Pés firmes e braços cruzados no peito. 3. Inicie com tronco flexionado para baixo. 4. Eleve o tronco usando a musculatura lombar. 5. Suba até formar linha reta com as pernas. 6. Desça controladamente sem relaxar completamente.', 'Costas'),
('Encolhimento (Halteres)', 'https://static.exercisedb.dev/media/NJzBsGJ.gif', '1. Em pé, segure um halter em cada mão ao lado do corpo. 2. Braços estendidos, ombros relaxados. 3. Eleve os ombros em direção às orelhas contraindo o trapézio. 4. Mantenha a contração por 1-2 segundos. 5. Abaixe os ombros controladamente. 6. Evite rotacionar os ombros, apenas movimento vertical.', 'Costas'),

-- PERNAS (7)
('Afundo (Halteres)', 'https://static.exercisedb.dev/media/XalXcvM.gif', '1. Em pé, segure halteres ao lado do corpo. 2. Dê um passo largo à frente com uma perna. 3. Desça flexionando ambos joelhos até 90 graus. 4. Joelho de trás próximo ao chão, da frente não passa da ponta do pé. 5. Empurre com a perna da frente para voltar. 6. Alterne as pernas ou complete séries de cada lado.', 'Pernas'),
('Agachamento (Halter)', 'https://static.exercisedb.dev/media/HsvHqgf.gif', '1. Em pé, segure halteres ao lado do corpo. 2. Pés na largura dos ombros, pontas ligeiramente para fora. 3. Desça flexionando joelhos e quadris como se fosse sentar. 4. Desça até coxas ficarem paralelas ao chão. 5. Mantenha peito erguido e peso nos calcanhares. 6. Empurre pelo chão para subir à posição inicial.', 'Pernas'),
('Agachamento Goblet (Halter)', 'https://static.exercisedb.dev/media/yn8yg1r.gif', '1. Segure um halter verticalmente contra o peito com ambas as mãos. 2. Pés na largura dos ombros, pontas para fora. 3. Desça em agachamento mantendo halter junto ao peito. 4. Desça até coxas paralelas, joelhos alinhados com pés. 5. Mantenha tronco ereto durante todo movimento. 6. Empurre pelos calcanhares para subir.', 'Pernas'),
('Agachamento Sumo (Barra)', 'https://static.exercisedb.dev/media/s7HX1BY.gif', '1. Posicione barra nas costas, pés bem mais largos que ombros. 2. Pontas dos pés apontadas para fora (45 graus). 3. Desça flexionando joelhos na direção dos pés. 4. Desça até coxas paralelas, mantendo tronco ereto. 5. Empurre o chão através dos calcanhares. 6. Foque na contração dos glúteos na subida.', 'Pernas'),
('Agachamento Frontal (Barra)', 'https://static.exercisedb.dev/media/zG0zs85.gif', '1. Posicione a barra na frente dos ombros sobre as clavículas. 2. Cotovelos altos, pegada ligeiramente mais larga que ombros. 3. Pés na largura dos ombros. 4. Desça mantendo tronco o mais ereto possível. 5. Joelhos acompanham direção dos pés. 6. Suba empurrando o chão, mantendo cotovelos altos.', 'Pernas'),
('Elevação de Panturrilha (Barra)', 'https://static.exercisedb.dev/media/8ozhUIZ.gif', '1. Em pé com barra apoiada nos ombros (trapézio). 2. Pés paralelos na largura dos quadris. 3. Eleve-se na ponta dos pés contraindo as panturrilhas. 4. Suba o máximo possível mantendo equilíbrio. 5. Mantenha contração por 1 segundo no topo. 6. Desça controladamente até calcanhares tocarem o chão.', 'Pernas'),
('Stiff (Barra)', 'https://static.exercisedb.dev/media/hrVQWvE.gif', '1. Em pé, segure a barra com pegada pronada na largura dos ombros. 2. Pés paralelos, joelhos ligeiramente flexionados. 3. Flexione o quadril empurrando o glúteo para trás. 4. Desça a barra próxima às pernas até sentir alongamento posterior. 5. Volte contraindo glúteos e posteriores da coxa. 6. Mantenha costas retas durante todo movimento.', 'Pernas'),

-- BÍCEPS (3)
('Rosca Direta (Barra)', 'https://static.exercisedb.dev/media/faHKVkK.gif', '1. Em pé, segure barra com pegada supinada na largura dos ombros. 2. Braços estendidos, cotovelos próximos ao corpo. 3. Flexione os cotovelos levantando a barra. 4. Contraia os bíceps subindo até máxima contração. 5. Mantenha cotovelos fixos, apenas antebraços se movem. 6. Desça controladamente resistindo ao peso.', 'Bíceps'),
('Rosca Concentrada (Barra)', 'https://static.exercisedb.dev/media/1V1gj1u.gif', '1. Sentado, segure barra com pegada supinada. 2. Apoie antebraços na parte interna das coxas. 3. Inicie com braços estendidos entre as pernas. 4. Flexione cotovelos contraindo os bíceps. 5. Foque na contração máxima no topo. 6. Desça lentamente mantendo tensão nos bíceps.', 'Bíceps'),
('Rosca Alternada (EZ Bar)', 'https://static.exercisedb.dev/media/jtFKbt5.gif', '1. Sentado, segure barra EZ com pegada supinada. 2. Apoie costas no encosto, pés no chão. 3. Inicie com braços estendidos. 4. Flexione cotovelos alternadamente ou simultaneamente. 5. Contraia bíceps no topo do movimento. 6. Desça controladamente mantendo tensão muscular.', 'Bíceps'),

-- TRÍCEPS (4)
('Tríceps Pulley (Barra Reta)', 'https://static.exercisedb.dev/media/3ZflifB.gif', '1. Em pé de frente para polia alta. 2. Segure barra reta com pegada pronada. 3. Cotovelos fixos próximos ao corpo. 4. Estenda antebraços empurrando barra para baixo. 5. Contraia tríceps na extensão completa. 6. Retorne controladamente, apenas antebraços se movem.', 'Tríceps'),
('Mergulho (Banco)', 'https://static.exercisedb.dev/media/X6C6i5Y.gif', '1. Apoie mãos na borda do banco, dedos para frente. 2. Estenda pernas à frente, calcanhares no chão. 3. Desça o corpo flexionando cotovelos para trás. 4. Desça até braços ficarem paralelos ao chão. 5. Empurre para cima estendendo braços completamente. 6. Mantenha corpo próximo ao banco.', 'Tríceps'),
('Tríceps Coice (Halter)', 'https://static.exercisedb.dev/media/W6PxUkg.gif', '1. Incline tronco para frente, joelhos ligeiramente flexionados. 2. Cotovelo junto ao corpo, braço paralelo ao chão. 3. Inicie com antebraço perpendicular ao chão. 4. Estenda cotovelo levando halter para trás. 5. Contraia tríceps na extensão completa. 6. Retorne controladamente, braço permanece fixo.', 'Tríceps'),
('Flexão Fechada', 'https://static.exercisedb.dev/media/x6KpKpq.gif', '1. Em prancha, posicione mãos próximas formando triângulo com dedos. 2. Corpo reto da cabeça aos calcanhares. 3. Desça flexionando braços, cotovelos próximos ao corpo. 4. Desça até peito quase tocar as mãos. 5. Empurre para cima contraindo tríceps. 6. Mantenha core contraído e corpo alinhado.', 'Tríceps'),

-- ABDÔMEN (2)
('Abdominal Supra (Crunch)', 'https://static.exercisedb.dev/media/DIVyqrU.gif', '1. Deitado de costas, joelhos flexionados, pés no chão. 2. Mãos atrás da cabeça ou cruzadas no peito. 3. Contraia abdômen elevando apenas a parte superior do tronco. 4. Suba até escápulas saírem do chão. 5. Contraia abdômen no topo por 1 segundo. 6. Desça controladamente sem relaxar completamente.', 'Abdômen'),
('Prancha Frontal', 'https://static.exercisedb.dev/media/4Jt8QsQ.gif', '1. Apoie-se nos antebraços e pontas dos pés. 2. Cotovelos alinhados sob os ombros. 3. Mantenha corpo reto como uma prancha. 4. Contraia abdômen, glúteos e pernas. 5. Respire normalmente mantendo a posição. 6. Evite elevar ou abaixar demais o quadril.', 'Abdômen'),

-- CARDIO / FUNCIONAL (9)
('Kettlebell Swing', 'https://static.exercisedb.dev/media/8ARQ9Hw.gif', '1. Em pé, segure kettlebell com ambas as mãos entre as pernas. 2. Pés na largura dos ombros, joelhos ligeiramente flexionados. 3. Flexione quadris empurrando glúteo para trás. 4. Impulsione quadris para frente balançando kettlebell até ombros. 5. Use força dos glúteos, não dos braços. 6. Controle a descida flexionando quadris novamente.', 'Funcional'),
('Burpee', 'https://static.exercisedb.dev/media/dK9394r.gif', '1. Em pé, pés na largura dos ombros. 2. Agache colocando mãos no chão. 3. Jogue pernas para trás entrando em prancha. 4. Faça uma flexão de braço (opcional). 5. Puxe pernas de volta ao agachamento. 6. Salte para cima estendendo braços acima da cabeça.', 'Cardio'),
('Burpee com Halter', 'https://static.exercisedb.dev/media/0JtKWum.gif', '1. Em pé segurando halteres ao lado do corpo. 2. Agache colocando halteres no chão. 3. Jogue pernas para trás mantendo mãos nos halteres. 4. Faça flexão apoiado nos halteres. 5. Volte ao agachamento e levante os halteres. 6. Finalize elevando halteres acima da cabeça.', 'Cardio'),
('Jack Burpee', 'https://static.exercisedb.dev/media/mr7pkqP.gif', '1. Inicie em pé com pés juntos. 2. Agache colocando mãos no chão. 3. Salte para posição de prancha. 4. Faça flexão de braço. 5. Volte ao agachamento com salto. 6. Salte para cima fazendo polichinelo (abrir e fechar pernas e braços).', 'Cardio'),
('Caminhada na Esteira (Inclinada)', 'https://static.exercisedb.dev/media/rjiM4L3.gif', '1. Ajuste inclinação da esteira conforme condicionamento. 2. Inicie com velocidade confortável de caminhada. 3. Mantenha postura ereta, braços balançando naturalmente. 4. Pise com calcanhar primeiro, depois ponta do pé. 5. Mantenha respiração controlada. 6. Aumente gradualmente inclinação ou velocidade conforme adaptação.', 'Cardio'),
('Bicicleta Ergométrica (Corrida)', 'https://static.exercisedb.dev/media/H1PESYI.gif', '1. Ajuste altura do selim na linha do quadril. 2. Posicione pés nos pedais, prenda com tiras se disponível. 3. Inicie pedalando em ritmo moderado. 4. Aumente resistência e velocidade simulando corrida. 5. Mantenha tronco ligeiramente inclinado à frente. 6. Alterne períodos de alta e baixa intensidade.', 'Cardio'),
('Bicicleta Ergométrica (Caminhada)', 'https://static.exercisedb.dev/media/a8VDgLw.gif', '1. Ajuste selim e guidão para posição confortável. 2. Inicie com resistência baixa. 3. Pedale em ritmo constante e confortável. 4. Mantenha postura ereta, core ativado. 5. Respire de forma controlada e ritmada. 6. Mantenha cadência steady por tempo determinado.', 'Cardio'),
('Elíptico (Caminhada)', 'https://static.exercisedb.dev/media/rjtuP6X.gif', '1. Posicione-se no elíptico segurando as barras móveis. 2. Inicie movimento suave alternando pernas. 3. Coordene braços e pernas simultaneamente. 4. Mantenha ritmo de caminhada confortável. 5. Core contraído, postura ereta. 6. Respire ritmadamente acompanhando movimento.', 'Cardio'),
('Elíptico (Pulsado)', 'https://static.exercisedb.dev/media/PCUYOMs.gif', '1. Posicione-se no elíptico em posição estável. 2. Alterne entre movimentos rápidos e lentos. 3. Faça 30 segundos intenso, 30 segundos moderado. 4. Mantenha coordenação braços-pernas. 5. Aumente resistência nos pulsos intensos. 6. Foque em variação de ritmo para maximizar queima calórica.', 'Cardio');

UPDATE tbl_exercicio 
SET gif = 'https://static.exercisedb.dev/media/hrVQWvE.gif' 
WHERE id = 30;

-- 5.3. Dados de Treino (Nova Estrutura)

INSERT INTO tbl_treino (nome, id_user)
VALUES 
('Treino A - Peito e Tríceps', 1),
('Treino B - Pernas', 2);

INSERT INTO tbl_serie (id_exercicio, peso, repeticoes)
VALUES
(1, 80.0, 10),
(2, 25.0, 12),
(3, 120.0, 8);

-- Ligação Treino-Exercício-Série
INSERT INTO tbl_exercicio_treino (id_treino, id_exercicio, id_serie)
VALUES
-- Treino 1 (Peito/Tríceps)
(1, 1, 1), -- Treino 1, Exercício 1 (Supino), usando a Série 1
(1, 2, 2), -- Treino 1, Exercício 2 (Tríceps), usando a Série 2
-- Treino 2 (Pernas)
(2, 3, 3); -- Treino 2, Exercício 3 (Agachamento), usando a Série 3
