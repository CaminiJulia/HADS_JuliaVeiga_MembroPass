import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
  UnprocessableEntityException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import {
  numeroCarteirinha,
  QrCarteirinha,
} from '../area-membro/qr-carteirinha';
import { BancoService } from '../banco/banco.service';
import { Datas } from '../comum/datas';
import { ConferirCheckinDto } from './dto/conferir-checkin.dto';
import { RegistrarCheckinDto } from './dto/registrar-checkin.dto';
import {
  avaliarCheckin,
  MENSAGEM_RECUSA,
  MotivoRecusa,
} from './regras-checkin';

interface LinhaLocal {
  id: string;
  nome: string;
  tipo: 'UNIDADE' | 'EVENTO';
  localizacao: string | null;
  data_inicio: string | null;
  data_fim: string | null;
  // Só na lista de locais (capa do evento ou foto da unidade).
  imagem?: Buffer | null;
  imagem_tipo?: string | null;
}

interface LinhaCarteirinha {
  carteirinha_id: string;
  qr_versao: number;
  status: 'ATIVA' | 'BLOQUEADA' | 'INVALIDADA';
  data_vencimento: string;
  membro_id: string;
  membro_nome: string;
  membro_status: 'ATIVO' | 'DESATIVADO' | 'CANCELADO';
  foto: Buffer | null;
  foto_tipo: string | null;
  plano_nome: string;
  plano_cor: string | null;
  plano_aceito: boolean;
}

type Forma = 'QR' | 'NUMERO';

interface LinhaCheckin {
  id: string;
  data_hora: Date;
  aprovado: boolean;
  motivo_recusa: MotivoRecusa | null;
  observacao: string | null;
  vencida: boolean;
  forma: Forma;
  membro_nome: string | null;
  plano_nome: string | null;
  plano_cor: string | null;
}

// A carteirinha e se o plano do membro é aceito no local ($2). Quem usa
// completa o WHERE: pelo id (QR Code) ou pelo número digitado.
const SQL_CARTEIRINHA = `
  SELECT c.id AS carteirinha_id, c.qr_versao, c.status, c.data_vencimento,
         m.id AS membro_id, m.nome AS membro_nome, m.status AS membro_status,
         m.foto, m.foto_tipo, p.nome AS plano_nome, p.cor AS plano_cor,
         EXISTS (
           SELECT 1 FROM unidade_evento_plano up
           WHERE up.unidade_evento_id = $2 AND up.plano_id = m.plano_id
         ) AS plano_aceito
  FROM carteirinha c
  JOIN membro m ON m.id = c.membro_id
  JOIN plano_associacao p ON p.id = m.plano_id
  WHERE m.organizacao_id = $1
`;

// Unidades sempre; eventos só nos dias do período.
const SQL_LOCAIS_DE_HOJE = `
  SELECT id, nome, tipo, localizacao, data_inicio, data_fim, imagem, imagem_tipo
  FROM unidade_evento
  WHERE organizacao_id = $1
    AND (tipo = 'UNIDADE' OR (data_inicio <= $2 AND data_fim >= $2))
`;

// Leitura aprovada pelo sistema, à espera da conferência do operador. Vai
// assinada para o app e volta na decisão: nada fica pendente no banco.
interface Conferencia {
  tipo: 'conferencia-checkin';
  org: string;
  op: string;
  local: string;
  membro: string;
  carteirinha: string;
  versao: number;
  vencida: boolean;
  forma: Forma;
  // Quando a leitura foi feita, em milissegundos.
  lidaEm: number;
}

// Tempo para o operador comparar o rosto com a foto e decidir.
const VALIDADE_CONFERENCIA_SEGUNDOS = 5 * 60;

// Recusa do operador: o texto padrão e, em "Outro", o que ele escreveu.
function mensagemDoRegistro(
  motivo: MotivoRecusa | null,
  observacao: string | null,
) {
  if (!motivo) return null;
  if (motivo === 'OUTRO' && observacao) {
    return `Recusada pelo operador: ${observacao}`;
  }
  return MENSAGEM_RECUSA[motivo];
}

// RF10: o operador lê o QR Code da carteirinha num local e o sistema confere
// a carteirinha. Se o sistema recusa, a leitura já fica registrada. Se aprova,
// o operador ainda confere se a pessoa é a da foto e libera ou recusa, com o
// motivo; só então a leitura é registrada.
@Injectable()
export class OperadorService {
  private readonly segredoConferencia: string;

  constructor(
    private readonly banco: BancoService,
    private readonly qr: QrCarteirinha,
    private readonly jwt: JwtService,
    config: ConfigService,
  ) {
    // Segredo próprio: um código de conferência nunca vale como login.
    this.segredoConferencia = `${config.getOrThrow<string>('JWT_SECRET')}:conferencia-checkin`;
  }

  // Onde o operador pode fazer check-in hoje.
  async locais(organizacaoId: string) {
    const linhas = await this.banco.consultar<LinhaLocal>(
      `${SQL_LOCAIS_DE_HOJE} ORDER BY tipo DESC, nome`,
      [organizacaoId, Datas.hoje()],
    );
    return linhas.map((l) => ({
      id: l.id,
      nome: l.nome,
      tipo: l.tipo,
      localizacao: l.localizacao,
      dataInicio: l.data_inicio,
      dataFim: l.data_fim,
      imagem: l.imagem ? l.imagem.toString('base64') : null,
      imagemTipo: l.imagem_tipo ?? null,
    }));
  }

  async registrar(
    operadorId: string,
    organizacaoId: string,
    dados: RegistrarCheckinDto,
  ) {
    const hoje = Datas.hoje();
    const local = await this.localDeHoje(
      organizacaoId,
      dados.unidadeEventoId,
      hoje,
    );

    if (dados.codigo !== undefined && dados.numero !== undefined) {
      throw new BadRequestException(
        'Envie o QR Code ou o número, não os dois.',
      );
    }
    const forma: Forma = dados.numero !== undefined ? 'NUMERO' : 'QR';
    const lida =
      forma === 'QR'
        ? await this.porQr(organizacaoId, local.id, dados.codigo!)
        : await this.porNumero(organizacaoId, local.id, dados.numero!);

    if (!lida) {
      const motivo = forma === 'QR' ? 'QR_INVALIDO' : 'NUMERO_INVALIDO';
      const registro = await this.gravar({
        organizacaoId,
        operadorId,
        local,
        membroId: null,
        motivo,
        vencida: false,
        forma,
      });
      return {
        ...registro,
        pendente: false,
        conferencia: null,
        aprovado: false,
        motivo,
        mensagem: MENSAGEM_RECUSA[motivo],
        vencida: false,
        forma,
        entradaAnteriorHoje: null,
        membro: null,
      };
    }
    const { carteirinha: c, versaoLida, qrExpirado } = lida;

    const { motivo, vencida } = avaliarCheckin(
      {
        membroAtivo: c.membro_status === 'ATIVO',
        status: c.status,
        versaoAtual: c.qr_versao,
        versaoLida,
        qrExpirado,
        planoAceito: c.plano_aceito,
        dataVencimento: c.data_vencimento,
      },
      hoje,
    );

    // Uma carteirinha passando duas vezes no mesmo dia merece atenção do
    // operador (pode estar sendo emprestada), mas não é recusada.
    const [anterior] = motivo
      ? []
      : await this.banco.consultar<{ data_hora: Date }>(
          `SELECT data_hora FROM checkin
           WHERE organizacao_id = $1 AND unidade_evento_id = $2 AND membro_id = $3
             AND aprovado AND data_hora >= $4::date
           ORDER BY data_hora DESC LIMIT 1`,
          [organizacaoId, local.id, c.membro_id, hoje],
        );

    const membro = dadosDoMembro(c);

    // O sistema recusou: registra já, sem precisar do operador.
    if (motivo) {
      const registro = await this.gravar({
        organizacaoId,
        operadorId,
        local,
        membroId: c.membro_id,
        motivo,
        vencida,
        forma,
      });
      return {
        ...registro,
        pendente: false,
        conferencia: null,
        aprovado: false,
        motivo,
        mensagem: MENSAGEM_RECUSA[motivo],
        vencida,
        forma,
        entradaAnteriorHoje: null,
        membro,
      };
    }

    // O sistema aprovou: falta o operador conferir a pessoa.
    const conferencia: Conferencia = {
      tipo: 'conferencia-checkin',
      org: organizacaoId,
      op: operadorId,
      local: local.id,
      membro: c.membro_id,
      carteirinha: c.carteirinha_id,
      versao: c.qr_versao,
      vencida,
      forma,
      lidaEm: Date.now(),
    };
    return {
      id: null,
      dataHora: new Date(),
      pendente: true,
      conferencia: await this.jwt.signAsync(conferencia, {
        secret: this.segredoConferencia,
        expiresIn: VALIDADE_CONFERENCIA_SEGUNDOS,
      }),
      aprovado: true,
      motivo: null,
      mensagem: null,
      vencida,
      forma,
      entradaAnteriorHoje: anterior?.data_hora ?? null,
      membro,
    };
  }

  // O operador conferiu a pessoa: libera ou recusa, e a leitura é registrada.
  // A carteirinha é conferida de novo: pode ter sido bloqueada nesse meio-tempo.
  async conferir(
    operadorId: string,
    organizacaoId: string,
    dados: ConferirCheckinDto,
  ) {
    let conf: Conferencia;
    try {
      conf = await this.jwt.verifyAsync<Conferencia>(dados.conferencia, {
        secret: this.segredoConferencia,
      });
    } catch {
      throw new BadRequestException(
        'A leitura expirou. Leia a carteirinha de novo.',
      );
    }
    if (
      conf.tipo !== 'conferencia-checkin' ||
      conf.org !== organizacaoId ||
      conf.op !== operadorId
    ) {
      throw new BadRequestException('Leia a carteirinha de novo.');
    }

    // Um toque duplo não pode registrar a mesma leitura duas vezes.
    const [jaConferida] = await this.banco.consultar<{ id: string }>(
      `SELECT id FROM checkin
       WHERE organizacao_id = $1 AND operador_id = $2 AND membro_id = $3
         AND unidade_evento_id = $4 AND data_hora >= to_timestamp($5 / 1000.0)
       LIMIT 1`,
      [organizacaoId, operadorId, conf.membro, conf.local, conf.lidaEm],
    );
    if (jaConferida) {
      throw new ConflictException('Esta leitura já foi conferida.');
    }

    const hoje = Datas.hoje();
    const local = await this.localDeHoje(organizacaoId, conf.local, hoje);
    const [c] = await this.banco.consultar<LinhaCarteirinha>(
      `${SQL_CARTEIRINHA} AND c.id = $3`,
      [organizacaoId, local.id, conf.carteirinha],
    );
    if (!c) {
      throw new BadRequestException(
        'Esta carteirinha não existe mais. Leia de novo.',
      );
    }
    const situacao = avaliarCheckin(
      {
        membroAtivo: c.membro_status === 'ATIVO',
        status: c.status,
        versaoAtual: c.qr_versao,
        versaoLida: conf.versao,
        qrExpirado: false,
        planoAceito: c.plano_aceito,
        dataVencimento: c.data_vencimento,
      },
      hoje,
    );

    const motivo: MotivoRecusa | null =
      situacao.motivo ?? (dados.liberar ? null : dados.motivo!);
    const observacao =
      !situacao.motivo && !dados.liberar ? (dados.observacao ?? null) : null;

    const registro = await this.gravar({
      organizacaoId,
      operadorId,
      local,
      membroId: c.membro_id,
      motivo,
      vencida: situacao.vencida,
      forma: conf.forma,
      observacao,
    });
    return {
      ...registro,
      pendente: false,
      conferencia: null,
      aprovado: motivo === null,
      motivo,
      mensagem: mensagemDoRegistro(motivo, observacao),
      vencida: situacao.vencida,
      forma: conf.forma,
      entradaAnteriorHoje: null,
      membro: dadosDoMembro(c),
    };
  }

  // Leituras de hoje no local, as mais recentes primeiro.
  async checkinsDeHoje(organizacaoId: string, unidadeEventoId: string) {
    const linhas = await this.banco.consultar<LinhaCheckin>(
      `SELECT ck.id, ck.data_hora, ck.aprovado, ck.motivo_recusa, ck.observacao, ck.vencida, ck.forma,
              m.nome AS membro_nome, p.nome AS plano_nome, p.cor AS plano_cor
       FROM checkin ck
       LEFT JOIN membro m ON m.id = ck.membro_id
       LEFT JOIN plano_associacao p ON p.id = m.plano_id
       WHERE ck.organizacao_id = $1 AND ck.unidade_evento_id = $2
         AND ck.data_hora >= $3::date
       ORDER BY ck.data_hora DESC
       LIMIT 200`,
      [organizacaoId, unidadeEventoId, Datas.hoje()],
    );
    return linhas.map((l) => ({
      id: l.id,
      dataHora: l.data_hora,
      aprovado: l.aprovado,
      motivo: l.motivo_recusa,
      mensagem: mensagemDoRegistro(l.motivo_recusa, l.observacao),
      vencida: l.vencida,
      forma: l.forma,
      membroNome: l.membro_nome,
      planoNome: l.plano_nome,
      planoCor: l.plano_cor,
    }));
  }

  // Assinatura válida; senão, nem procura o membro. A carteirinha precisa ser
  // da organização do operador. Expirado (captura de tela) ainda identifica
  // o membro: a recusa fica registrada no nome dele.
  private async porQr(organizacaoId: string, localId: string, codigo: string) {
    const lido = this.qr.ler(codigo);
    if (!lido.ok && lido.motivo === 'invalido') return null;
    const { carteirinhaId, versao } = lido;
    const [carteirinha] = await this.banco.consultar<LinhaCarteirinha>(
      `${SQL_CARTEIRINHA} AND c.id = $3`,
      [organizacaoId, localId, carteirinhaId],
    );
    return carteirinha
      ? { carteirinha, versaoLida: versao, qrExpirado: !lido.ok }
      : null;
  }

  // O número são os 8 primeiros caracteres do id (numeroCarteirinha). Não
  // tem versão como o QR: quem garante é o operador, conferindo a foto.
  private async porNumero(
    organizacaoId: string,
    localId: string,
    numero: string,
  ) {
    const linhas = await this.banco.consultar<LinhaCarteirinha>(
      `${SQL_CARTEIRINHA} AND left(c.id::text, 8) = lower($3) LIMIT 2`,
      [organizacaoId, localId, numero],
    );
    if (linhas.length > 1) {
      throw new UnprocessableEntityException(
        'Mais de uma carteirinha com este número. Use o QR Code.',
      );
    }
    const [carteirinha] = linhas;
    return carteirinha
      ? { carteirinha, versaoLida: carteirinha.qr_versao, qrExpirado: false }
      : null;
  }

  private async localDeHoje(organizacaoId: string, id: string, hoje: string) {
    const [local] = await this.banco.consultar<LinhaLocal>(
      'SELECT id, nome, tipo, data_inicio, data_fim FROM unidade_evento WHERE organizacao_id = $1 AND id = $2',
      [organizacaoId, id],
    );
    // 404 e 409 avisam o app que o local escolhido deixou de valer.
    if (!local) throw new NotFoundException('Local não encontrado.');
    if (
      local.tipo === 'EVENTO' &&
      (local.data_inicio! > hoje || local.data_fim! < hoje)
    ) {
      throw new ConflictException(
        'Este evento não está acontecendo hoje. Escolha outro local.',
      );
    }
    return local;
  }

  private async gravar(d: {
    organizacaoId: string;
    operadorId: string;
    local: LinhaLocal;
    membroId: string | null;
    motivo: MotivoRecusa | null;
    vencida: boolean;
    forma: Forma;
    observacao?: string | null;
  }) {
    const [registro] = await this.banco.consultar<{
      id: string;
      data_hora: Date;
    }>(
      `INSERT INTO checkin (organizacao_id, operador_id, unidade_evento_id, local_nome,
                            membro_id, aprovado, motivo_recusa, vencida, forma, observacao)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
       RETURNING id, data_hora`,
      [
        d.organizacaoId,
        d.operadorId,
        d.local.id,
        d.local.nome,
        d.membroId,
        d.motivo === null,
        d.motivo,
        d.vencida,
        d.forma,
        d.observacao ?? null,
      ],
    );
    return { id: registro.id, dataHora: registro.data_hora };
  }
}

// O que o operador vê do membro para conferir: foto, nome, plano e número.
function dadosDoMembro(c: LinhaCarteirinha) {
  return {
    nome: c.membro_nome,
    foto: c.foto ? c.foto.toString('base64') : null,
    fotoTipo: c.foto_tipo,
    numero: numeroCarteirinha(c.carteirinha_id),
    planoNome: c.plano_nome,
    planoCor: c.plano_cor,
    dataVencimento: c.data_vencimento,
  };
}
