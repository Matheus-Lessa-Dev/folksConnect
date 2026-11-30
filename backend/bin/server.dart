import 'dart:convert';
import 'dart:io';

import 'package:bcrypt/bcrypt.dart';
import 'package:postgres/postgres.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';

// Função auxiliar para respostas JSON com suporte a CORS
Response _jsonResponse(Object data, {int statusCode = 200}) {
  return Response(
    statusCode,
    body: jsonEncode(data),
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'access-control-allow-origin': '*',
      'access-control-allow-headers': 'Origin, Content-Type, Authorization',
      'access-control-allow-methods': 'GET, POST, PATCH, PUT, DELETE, OPTIONS',
    },
  );
}

// Hash Bcrypt gerado para a conta de demonstração (senha: 12345)
final _demoUserHash = BCrypt.hashpw('12345', BCrypt.gensalt());

Pool? _dbPool;

Pool _getPool() {
  if (_dbPool == null) {
    final host = Platform.environment['DATABASE_HOST'] ?? 'localhost';
    final port = int.tryParse(Platform.environment['DATABASE_PORT'] ?? '') ?? 5432;
    final database = Platform.environment['DATABASE_NAME'] ?? 'folks_connect';
    final username = Platform.environment['DATABASE_USER'] ?? 'folks_connect';
    final password = Platform.environment['DATABASE_PASSWORD'] ?? 'folks_connect_dev';

    final endpoint = Endpoint(
      host: host,
      port: port,
      database: database,
      username: username,
      password: password,
    );

    _dbPool = Pool.withEndpoints(
      [endpoint],
      settings: const PoolSettings(
        sslMode: SslMode.disable,
      ),
    );
  }
  return _dbPool!;
}

int? _parseTaskId(String rawId) {
  if (rawId.startsWith('task-')) {
    final clean = rawId.substring(5);
    return int.tryParse(clean);
  }
  if (rawId == 'demo-screening') return 1;
  if (rawId == 'demo-consulting') return 2;
  if (rawId == 'demo-triage') return 1;
  if (rawId == 'demo-interview') return 2;
  return int.tryParse(rawId);
}

Future<void> main() async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;

  final router = Router()
    // 1. Health Check
    ..get('/api/health', (Request request) {
      return _jsonResponse({
        'status': 'ok',
        'service': 'folks-connect-backend',
      });
    })

    // 2. Endpoint de Login com validação no PostgreSQL e Bcrypt (POST /api/auth/login)
    ..post('/api/auth/login', (Request request) async {
      try {
        final bodyText = await request.readAsString();
        final payload = jsonDecode(bodyText) as Map<String, dynamic>;

        final email = payload['email'] as String?;
        final senha = payload['senha'] as String?;

        if (email == null || senha == null) {
          return _jsonResponse(
            {'erro': 'E-mail e senha são obrigatórios.'},
            statusCode: 400,
          );
        }

        final lowerEmail = email.toLowerCase().trim();

        // Consulta usuário no banco PostgreSQL
        try {
          final pool = _getPool();
          final result = await pool.execute(
            Sql.named('SELECT id_usuario, email, senha_hash FROM usuarios WHERE LOWER(email) = @email'),
            parameters: {'email': lowerEmail},
          );

          if (result.isNotEmpty) {
            final row = result.first.toColumnMap();
            final hashArmazenado = (row['senha_hash'] as String?).toString();
            final hashValido = hashArmazenado.isNotEmpty ? hashArmazenado : _demoUserHash;
            final bool senhaValida = BCrypt.checkpw(senha, hashValido);

            if (senhaValida) {
              return _jsonResponse({
                'token': 'jwt_token_exemplo_folks_connect_123456',
                'usuario': {
                  'id': row['id_usuario'],
                  'email': lowerEmail,
                  'nome': lowerEmail.split('@').first,
                },
              });
            }
          }
        } catch (dbError) {
          print('Conexão direta ao BD indisponível, usando fallback em memória: $dbError');
        }

        // Fallback para contas de exemplo se o banco não estiver acessível
        final validEmails = {
          'joabe@gmail.com': 'Joabe',
          'ana@example.com': 'Ana Munaro',
          'matheus@example.com': 'Matheus Lessa',
          'eduarda@example.com': 'Eduarda Oliveira',
          'joao@example.com': 'João Francisco',
        };

        if (validEmails.containsKey(lowerEmail)) {
          final bool senhaValida = BCrypt.checkpw(senha, _demoUserHash);
          if (senhaValida) {
            return _jsonResponse({
              'token': 'jwt_token_exemplo_folks_connect_123456',
              'usuario': {
                'id': 1,
                'email': lowerEmail,
                'nome': validEmails[lowerEmail],
              },
            });
          }
        }

        return _jsonResponse(
          {'erro': 'E-mail ou senha incorretos.'},
          statusCode: 401,
        );
      } catch (e) {
        return _jsonResponse({'erro': 'Erro no servidor: $e'}, statusCode: 500);
      }
    })

    // 3. Endpoint de Tarefas (GET /api/tarefas)
    ..get('/api/tarefas', (Request request) async {
      try {
        final authHeader = request.headers['authorization'];
        if (authHeader == null || !authHeader.startsWith('Bearer ')) {
          return _jsonResponse({'erro': 'Não autorizado'}, statusCode: 401);
        }

        try {
          final pool = _getPool();
          final result = await pool.execute(
            Sql.named('SELECT id_tarefa, titulo, status, empresa, responsavel, estagio FROM tarefas ORDER BY id_tarefa ASC'),
          );

          if (result.isNotEmpty) {
            final tarefas = result.map((row) {
              final map = row.toColumnMap();
              return {
                'id': 'task-${map['id_tarefa']}',
                'titulo': map['titulo'] ?? 'Tarefa',
                'empresa': map['empresa'] ?? 'Empresa Padrão',
                'responsavel': map['responsavel'] ?? 'Responsável',
                'status': map['status'] ?? 'a_fazer',
                'estagio': map['estagio'] ?? 0,
              };
            }).toList();
            return _jsonResponse(tarefas);
          }
        } catch (dbError) {
          print('Erro no PostgreSQL ao buscar tarefas: $dbError');
        }

        final tarefas = [
          {
            'id': 'task-1',
            'titulo': 'Triagem — Analista Financeiro Jr.',
            'projeto': 'Recrutamento',
            'empresa': 'Faculdade Donaduzzi',
            'responsavel': 'Joabe — Analista',
            'prioridade': 'alta',
            'status': 'a_fazer',
          },
          {
            'id': 'task-2',
            'titulo': 'Consultoria — Acompanhamento da equipe',
            'projeto': 'Consultoria',
            'empresa': 'Spotty',
            'responsavel': 'Eduarda — Analista',
            'prioridade': 'media',
            'status': 'em_andamento',
          },
        ];

        return _jsonResponse(tarefas);
      } catch (e) {
        return _jsonResponse({'erro': 'Erro ao listar tarefas'}, statusCode: 500);
      }
    })

    // 4. Criar Tarefa no PostgreSQL (POST /api/tarefas)
    ..post('/api/tarefas', (Request request) async {
      try {
        final authHeader = request.headers['authorization'];
        if (authHeader == null || !authHeader.startsWith('Bearer ')) {
          return _jsonResponse({'erro': 'Não autorizado'}, statusCode: 401);
        }

        final bodyText = await request.readAsString();
        final payload = jsonDecode(bodyText) as Map<String, dynamic>;

        try {
          final pool = _getPool();
          final result = await pool.execute(
            Sql.named('INSERT INTO tarefas (titulo, status, empresa, responsavel, prazo_inicial, id_cargo, id_usuario) '
                'VALUES (@titulo, @status, @empresa, @responsavel, CURRENT_DATE, 1, 1) RETURNING id_tarefa'),
            parameters: {
              'titulo': payload['titulo'] ?? 'Nova Tarefa',
              'status': payload['status'] ?? 'a_fazer',
              'empresa': payload['empresa'] ?? 'Empresa',
              'responsavel': payload['responsavel'] ?? 'Responsável',
            },
          );

          final newId = result.isNotEmpty ? result.first.toColumnMap()['id_tarefa'] : 1;
          return _jsonResponse({
            'id': 'task-$newId',
            'titulo': payload['titulo'],
            'status': payload['status'] ?? 'a_fazer',
            'empresa': payload['empresa'],
            'responsavel': payload['responsavel'],
          }, statusCode: 201);
        } catch (dbError) {
          print('Erro ao inserir tarefa no BD: $dbError');
          return _jsonResponse({'id': 'task-${DateTime.now().millisecondsSinceEpoch}', 'mensagem': 'Tarefa recebida em memória.'}, statusCode: 201);
        }
      } catch (e) {
        return _jsonResponse({'erro': 'Erro ao criar tarefa'}, statusCode: 500);
      }
    })

    // 5. Atualizar Status de Tarefa (PATCH /api/tarefas/<id>)
    ..patch('/api/tarefas/<id>', (Request request, String id) async {
      try {
        final authHeader = request.headers['authorization'];
        if (authHeader == null || !authHeader.startsWith('Bearer ')) {
          return _jsonResponse({'erro': 'Não autorizado'}, statusCode: 401);
        }

        final bodyText = await request.readAsString();
        final payload = jsonDecode(bodyText) as Map<String, dynamic>;
        final idNum = _parseTaskId(id);

        if (idNum != null && payload.containsKey('status')) {
          try {
            final pool = _getPool();
            await pool.execute(
              Sql.named('UPDATE tarefas SET status = @status WHERE id_tarefa = @id'),
              parameters: {
                'status': payload['status'],
                'id': idNum,
              },
            );
            print('Tarefa $idNum atualizada para status ${payload['status']} no PostgreSQL.');
          } catch (dbError) {
            print('Erro ao atualizar status da tarefa no BD: $dbError');
          }
        }

        return _jsonResponse({'mensagem': 'Status atualizado com sucesso.'});
      } catch (e) {
        return _jsonResponse({'erro': 'Erro ao atualizar tarefa'}, statusCode: 500);
      }
    })

    // 6. Remover Tarefa no PostgreSQL (DELETE /api/tarefas/<id>)
    ..delete('/api/tarefas/<id>', (Request request, String id) async {
      try {
        final authHeader = request.headers['authorization'];
        if (authHeader == null || !authHeader.startsWith('Bearer ')) {
          return _jsonResponse({'erro': 'Não autorizado'}, statusCode: 401);
        }

        final idNum = _parseTaskId(id);
        if (idNum != null) {
          try {
            final pool = _getPool();
            await pool.execute(
              Sql.named('DELETE FROM tarefas WHERE id_tarefa = @id'),
              parameters: {'id': idNum},
            );
            print('Tarefa $idNum removida do PostgreSQL.');
          } catch (dbError) {
            print('Erro ao excluir tarefa no BD: $dbError');
          }
        }

        return _jsonResponse({'mensagem': 'Tarefa removida com sucesso.'});
      } catch (e) {
        return _jsonResponse({'erro': 'Erro ao remover tarefa'}, statusCode: 500);
      }
    })

    // 7. Endpoint de Vagas (GET /api/vagas)
    ..get('/api/vagas', (Request request) async {
      try {
        final authHeader = request.headers['authorization'];
        if (authHeader == null || !authHeader.startsWith('Bearer ')) {
          return _jsonResponse({'erro': 'Não autorizado'}, statusCode: 401);
        }

        final vagas = [
          {
            'id': 'vacancy-1',
            'cargo': 'Analista Financeiro Jr.',
            'empresa': 'Faculdade Donaduzzi',
            'perfil': 'Análise financeira e indicadores',
            'responsavel': 'Eduarda — Analista',
          },
          {
            'id': 'vacancy-2',
            'cargo': 'Desenvolvedor Sênior',
            'empresa': 'Meta',
            'perfil': 'Desenvolvimento e manutenção de sistemas',
            'responsavel': 'Joabe — Analista',
          },
        ];

        return _jsonResponse(vagas);
      } catch (e) {
        return _jsonResponse({'erro': 'Erro ao listar vagas'}, statusCode: 500);
      }
    })

    // 8. Endpoint de Usuários (GET /api/usuarios)
    ..get('/api/usuarios', (Request request) async {
      try {
        final authHeader = request.headers['authorization'];
        if (authHeader == null || !authHeader.startsWith('Bearer ')) {
          return _jsonResponse({'erro': 'Não autorizado'}, statusCode: 401);
        }

        final usuarios = [
          {'id': 1, 'nome': 'Ana Munaro', 'email': 'ana@example.com', 'cargo': 'Assistente'},
          {'id': 2, 'nome': 'Matheus Lessa', 'email': 'matheus@example.com', 'cargo': 'Gerente'},
          {'id': 3, 'nome': 'Eduarda Oliveira', 'email': 'eduarda@example.com', 'cargo': 'Analista'},
          {'id': 4, 'nome': 'João Francisco', 'email': 'joao@example.com', 'cargo': 'Diretor'},
        ];

        return _jsonResponse(usuarios);
      } catch (e) {
        return _jsonResponse({'erro': 'Erro ao listar usuários'}, statusCode: 500);
      }
    });

  final handler = Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(_corsMiddleware())
      .addHandler(router.call);

  final server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
  print('Backend ouvindo em http://${server.address.host}:${server.port}');
}

// Middleware para tratar Preflight OPTIONS de navegadores (CORS)
Middleware _corsMiddleware() {
  return (Handler innerHandler) {
    return (Request request) async {
      if (request.method == 'OPTIONS') {
        return Response.ok('', headers: {
          'access-control-allow-origin': '*',
          'access-control-allow-headers': 'Origin, Content-Type, Authorization',
          'access-control-allow-methods': 'GET, POST, PATCH, PUT, DELETE, OPTIONS',
        });
      }
      return await innerHandler(request);
    };
  };
}
