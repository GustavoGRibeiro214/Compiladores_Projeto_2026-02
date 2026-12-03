%{
#include <stdio.h>

int yylex(void);
void yyerror(const char *s);

/* Posicao do token atual vinda do lexer.l e flag de erro semantico */
extern int token_line;
extern int token_column;
int erro_semantico = 0;

/* Codigos de tipo da linguagem */
#define TIPO_ERRO  0
#define TIPO_INT   1
#define TIPO_FLOAT 2

#define MAX_SIMBOLOS 256

void gerar_rotulo(const char rotulo[]) {
    printf("%s:\n", rotulo);
}

void gerar_goto(const char rotulo[]) {
    printf("goto %s\n", rotulo);
}

void gerar_if_false(const char endereco[], const char rotulo[]) {
    printf("ifFalse %s goto %s\n", endereco, rotulo);
}

/* Entrada da Tabela de Simbolos com escopo aninhado */
typedef struct {
    char nome[50];
    int tipo;
    int escopo;
} Simbolo;

Simbolo tabela[MAX_SIMBOLOS];
int total_simbolos = 0;
int escopo_atual = 0;

/* Funções auxiliares de manipulacao de strings em C puro.
   Implementadas manualmente com lacos 'while' para substituir strcpy() e strcmp()
   sem depender da biblioteca <string.h>, mantendo o codigo restrito aos recursos
   basicos da linguagem C utilizados na disciplina. */

/* Copia os caracteres de 'origem' para 'destino' ate encontrar '\0'
   ou atingir o limite seguro de 49 caracteres (reservando a 50a posicao para '\0'). */
void copiar_texto(char destino[], const char origem[]) {
    int i = 0;
    while (origem[i] != '\0' && i < 49) {
        destino[i] = origem[i];
        i++;
    }
    destino[i] = '\0';
}

/* Compara duas strings caractere por caractere.
   Retorna 1 se forem identicas ate o '\0', ou 0 caso contrario. */
int textos_iguais(const char a[], const char b[]) {
    int i = 0;
    while (a[i] != '\0' && b[i] != '\0') {
        if (a[i] != b[i]) {
            return 0;
        }
        i++;
    }
    return (a[i] == b[i]);
}

const char* nome_tipo(int t) {
    if (t == TIPO_INT) return "int";
    if (t == TIPO_FLOAT) return "float";
    return "erro";
}

/* Gerenciamento de escopos aninhados em { } */
void abrir_escopo(void) {
    escopo_atual++;
}

void fechar_escopo(void) {
    while (total_simbolos > 0 && tabela[total_simbolos - 1].escopo == escopo_atual) {
        total_simbolos--;
    }
    if (escopo_atual > 0) {
        escopo_atual--;
    }
}

/* Insere simbolo no escopo atual; acusa erro se ja existir neste mesmo escopo */
int inserir_simbolo(const char *nome, int tipo, int linha, int coluna) {
    int i;
    for (i = total_simbolos - 1; i >= 0; i--) {
        if (tabela[i].escopo < escopo_atual) {
            break;
        }
        if (textos_iguais(tabela[i].nome, nome)) {
            erro_semantico = 1;
            fprintf(stderr,
                "Erro semantico na linha %d, coluna %d: variavel '%s' ja declarada neste escopo (nivel %d).\n",
                linha, coluna, nome, escopo_atual);
            return 0;
        }
    }

    if (total_simbolos >= MAX_SIMBOLOS) {
        erro_semantico = 1;
        fprintf(stderr, "Erro fatal: limite da tabela de simbolos excedido.\n");
        return 0;
    }

    copiar_texto(tabela[total_simbolos].nome, nome);
    tabela[total_simbolos].tipo = tipo;
    tabela[total_simbolos].escopo = escopo_atual;
    total_simbolos++;

    printf("[TS] Inserido: '%s' | tipo: %s | escopo: %d\n",
           nome, nome_tipo(tipo), escopo_atual);
    return 1;
}

/* Busca simbolo do escopo mais interno para o global; acusa erro se nao declarado */
int buscar_simbolo(const char *nome, int linha, int coluna) {
    int i;
    for (i = total_simbolos - 1; i >= 0; i--) {
        if (textos_iguais(tabela[i].nome, nome)) {
            return i;
        }
    }

    erro_semantico = 1;
    fprintf(stderr,
        "Erro semantico na linha %d, coluna %d: variavel '%s' nao declarada.\n",
        linha, coluna, nome);
    return -1;
}

int eh_numerico(int tipo) {
    return tipo == TIPO_INT || tipo == TIPO_FLOAT;
}

/* Verifica compatibilidade de tipos na atribuicao (var = expr) */

void verificar_atribuicao(int tipo_var, int tipo_expr, const char *nome_var, int linha, int coluna) {
    if (tipo_var == TIPO_ERRO || tipo_expr == TIPO_ERRO) {
        return;
    }
    if (tipo_var == TIPO_INT && tipo_expr == TIPO_FLOAT) {
        erro_semantico = 1;
        fprintf(stderr,
            "Erro semantico na linha %d, coluna %d: tipos incompativeis na atribuicao para '%s' (esperado '%s', recebido '%s').\n",
            linha, coluna, nome_var, nome_tipo(tipo_var), nome_tipo(tipo_expr));
    }
}

/* Verificar se os tipos passados correspondem aos tipos numericos (INT ou FLOAT) */

int verificar_binaria_numerica(int t1, int t2, const char *op, int linha, int coluna) {
    if (t1 == TIPO_ERRO || t2 == TIPO_ERRO) {
        return TIPO_ERRO;
    }

    if (!eh_numerico(t1) || !eh_numerico(t2)) {
        erro_semantico = 1;
        fprintf(stderr,
            "Erro semantico na linha %d, coluna %d: operador '%s' exige operandos numericos.\n",
            linha, coluna, op);
        return TIPO_ERRO;
    }

    return TIPO_INT;
}

/* Verificar se o tipo passado para a expr em NOT expr é um tipo numerico*/

int verificar_not(int tipo, int linha, int coluna) {
    if (tipo == TIPO_ERRO) {
        return TIPO_ERRO;
    }

    if (!eh_numerico(tipo)) {
        erro_semantico = 1;
        fprintf(stderr,
            "Erro semantico na linha %d, coluna %d: operador '!' exige operando numerico.\n",
            linha, coluna);
        return TIPO_ERRO;
    }

    return TIPO_INT;
}

/* Verificar se o tipo passado para as definições de condicionais são tipo numerico*/

void verificar_condicao(int tipo, int linha, int coluna, const char *contexto) {
    if (tipo == TIPO_ERRO) {
        return;
    }

    if (!eh_numerico(tipo)) {
        erro_semantico = 1;
        fprintf(stderr,
            "Erro semantico na linha %d, coluna %d: condicao do %s deve ser numerica.\n",
            linha, coluna, contexto);
    }
}

/* Verificar se o tipo passado para a definição de unario é um tipo numerico*/

int verificar_aritmetica(int t1, int t2, const char *op, int linha, int coluna) {
    if (t1 == TIPO_ERRO || t2 == TIPO_ERRO) {
        return TIPO_ERRO;
    }

    if (!eh_numerico(t1) || !eh_numerico(t2)) {
        erro_semantico = 1;
        fprintf(stderr,
            "Erro semantico na linha %d, coluna %d: operador '%s' exige operandos numericos.\n",
            linha, coluna, op);
        return TIPO_ERRO;
    }

    if (textos_iguais(op, "%")) {
        if (t1 != TIPO_INT || t2 != TIPO_INT) {
            erro_semantico = 1;
            fprintf(stderr,
                "Erro semantico na linha %d, coluna %d: operador '%%' aceita apenas operandos int.\n",
                linha, coluna);
            return TIPO_ERRO;
        }

        return TIPO_INT;
    }

    if (t1 == TIPO_FLOAT || t2 == TIPO_FLOAT) {
        return TIPO_FLOAT;
    }

    return TIPO_INT;
}

/* Verificação de tipos e promocao implicita nas expressoes aritmeticas.
   Parametros:
     t1, t2: tipo do operando (TIPO_INT, TIPO_FLOAT ou TIPO_ERRO)
     op: string com o operador ("+", "-", "*", "/" ou "%")
     linha, coluna: posicao no codigo-fonte para reportar eventuais erros */

int verificar_aritmetica(int t1, int t2, const char *op, int linha, int coluna) {
    /* 1. Propagação de erro, se um dos operandos ja falhou antes,
          retorna TIPO_ERRO imediatamente sem emitir mensagem duplicada. */
    if (t1 == TIPO_ERRO || t2 == TIPO_ERRO) {
        return TIPO_ERRO;
    }

    if (!eh_numerico(t1) || !eh_numerico(t2)) {
        erro_semantico = 1;
        fprintf(stderr,
            "Erro semantico na linha %d, coluna %d: operador '%s' exige operandos numericos.\n",
            linha, coluna, op);
        return TIPO_ERRO;
    }

    /* 2. Regra do operador '%' (modulo):
          Nao aceita float. Ambos os operandos devem ser obrigatoriamente TIPO_INT. */
    if (textos_iguais(op, "%")) {
        if (t1 != TIPO_INT || t2 != TIPO_INT) {
            erro_semantico = 1;
            fprintf(stderr,
                "Erro semantico na linha %d, coluna %d: operador '%%' aceita apenas operandos do tipo 'int' (recebido '%s' e '%s').\n",
                linha, coluna, nome_tipo(t1), nome_tipo(t2));
            return TIPO_ERRO;
        }
        return TIPO_INT;
    }

    /* 3. Regra de promocao implicita para '+', '-', '*' e '/':
          Se pelo menos um dos operandos for 'float', o operando 'int' e promovido
          implicitamente para 'float', fazendo toda a expressao resultar em TIPO_FLOAT. */
    if (t1 == TIPO_FLOAT || t2 == TIPO_FLOAT) {
        return TIPO_FLOAT;
    }

    /* 4. Caso padrao: ambos os operandos sao 'int', logo o resultado e TIPO_INT. */
    return TIPO_INT;
}

%}

/* Union para atributos sintetizados e herdados */
%union {
    char nome[50];
    int tipo;
}

%token INT FLOAT
%token <nome> ID
%token INT_NUMBER FLOAT_NUMBER
%token IF ELSE WHILE PRINT READ
%token PLUS MINUS MULT DIV MOD
%token ATTRIBUTION AND OR NOT
%token GT LT GE LE EE NE
%token SEMI COMMA
%token OPEN_PARENTHESES CLOSE_PARENTHESES
%token OPEN_BRACES CLOSE_BRACES

/* Não-terminais que carregam tipo sintetizado */
%type <tipo> type expr operando

/* Resolucao do "dangling else":
   IFX e um token ficticio que da ao "if sem else" uma precedencia
   MENOR que a do ELSE. Quando o parser tem "if (...) comando" e o proximo
   token e ELSE, ele compara a regra (IFX) com o token (ELSE): como ELSE
   e mais forte, ele DESLOCA (shift) e casa o else com o if mais proximo. */
%nonassoc IFX
%nonassoc ELSE

/* Precedencia Menor -> Maior*/
%left OR
%left AND
%left EE NE
%left LT GT LE GE
%left PLUS MINUS
%left MULT DIV MOD
%right NOT UMINUS

%%

/* Todos os comandos passam por aqui */

/* Blocos de comandos */
/* bloco pode ser vazio: permite "{ }" e tambem programa vazio, ja que bloco e o simbolo inicial da gramatica */

bloco : /* vazio */
      | comandos
      ;

comandos : comando
         | comandos comando
         ;

comando : decl
        | atrib
        | cond
        | loop
        | print
        | read
	| bloco_sep
	/* Recuperacao de erro (modo panico): ao encontrar um erro dentro de um comando,
	descarta tokens ate o proximo ';' e retoma a analise. yyerrok sai do modo de erro
	para que erros seguintes tambem sejam reportados */
        | error SEMI { yyerrok; } 
        ;



/* Declarações e atribuições */

/* A ação intermediaria guarda o tipo sintetizado de 'type' ($1) em $<tipo>$,
   que fica exatamente na posicao $0 da pilha para ser herdado por 'list_decl' */
decl : type ID { $<tipo>$ = $1; inserir_simbolo($2, $1, token_line, token_column); } list_decl SEMI
     ;

/* Lista de declaracao: permite varias variaveis e/ou inicializacao na mesma declaracao. EX: int x, y = 2, z; */

/* $<tipo>0 recupera o atributo herdado (inh) vindo do irmao a esquerda na pilha.
   Quando ha inicializacao (ATTRIBUTION expr), tambem verifica compatibilidade de tipos! */
list_decl : /* vazio */
          | ATTRIBUTION expr
            {
                /* $<tipo>0 e o tipo da variavel declarada imediatamente a esquerda */
                verificar_atribuicao($<tipo>0, $2, "variavel inicializada", token_line, token_column);
            }
          | ATTRIBUTION expr COMMA ID
            {
                verificar_atribuicao($<tipo>0, $2, "variavel inicializada", token_line, token_column);
                $<tipo>$ = $<tipo>0;
                inserir_simbolo($4, $<tipo>0, token_line, token_column);
            }
            list_decl
          | COMMA ID
            {
                $<tipo>$ = $<tipo>0;
                inserir_simbolo($2, $<tipo>0, token_line, token_column);
            }
            list_decl
          ;

/* Busca o simbolo do lado esquerdo, guarda seu tipo na pilha ($<tipo>$)
   e verifica se o tipo da expressao ($4) e compativel com o tipo da variavel */
atrib : ID
        {
            int idx = buscar_simbolo($1, token_line, token_column);
            if (idx != -1) {
                $<tipo>$ = tabela[idx].tipo;
            } else {
                $<tipo>$ = TIPO_ERRO;
            }
        }
        ATTRIBUTION expr SEMI
        {
            verificar_atribuicao($<tipo>2, $4, $1, token_line, token_column);
        }
      ;

/* Valores usados nas atribuicoes e expressões*/

/* Cada operando sintetiza seu proprio tipo ($$) para subir na arvore */
operando : ID
           {
               int idx = buscar_simbolo($1, token_line, token_column);
               if (idx != -1) {
                   $$ = tabela[idx].tipo;
               } else {
                   $$ = TIPO_ERRO;
               }
           }
	 | INT_NUMBER   { $$ = TIPO_INT; }
	 | FLOAT_NUMBER { $$ = TIPO_FLOAT; }
	 ;


/* Condicionais IF e ELSE
   O corpo do if/else e qualquer "comando": com chaves (bloco_sep) ou sem.
   "else if" nao precisa de regra propria: o comando apos o ELSE pode ser
   outro cond. */

cond : IF OPEN_PARENTHESES expr CLOSE_PARENTHESES 
       {
           verificar_condicao($3, token_line, token_column, "if");
       }
        comando %prec IFX
     | IF OPEN_PARENTHESES expr CLOSE_PARENTHESES 
       {
           verificar_condicao($3, token_line, token_column, "if");
       }
       comando ELSE comando
     ;


/* Loop while */
/* Semelhante ao IF/ELSE permite o uso com chaves "{ }" e/ou sem quando na frente do while, seguindo a mesma logica */
loop : WHILE OPEN_PARENTHESES expr CLOSE_PARENTHESES 
       {
           verificar_condicao($3, token_line, token_column, "while");
       }
       comando
     ;

/* Print precisa obrigatoramente de um argumento*/

print : PRINT OPEN_PARENTHESES expr CLOSE_PARENTHESES SEMI
      ;

/* Read */
/* Uso obrigatorio de algum parametro para a leitura*/
read : READ OPEN_PARENTHESES ID { buscar_simbolo($3, token_line, token_column); } CLOSE_PARENTHESES SEMI
     ;

/* bloco de chaves separado */

/* Abre novo escopo ao entrar em '{' e fecha ao sair em '}' */
bloco_sep : OPEN_BRACES { abrir_escopo(); } bloco CLOSE_BRACES { fechar_escopo(); }
          ;

/*EXPRESSÕES*/
expr : expr OR expr   { $$ = verificar_binaria_numerica($1, $3, "||", token_line, token_column); }
     | expr AND expr  { $$ = verificar_binaria_numerica($1, $3, "&&", token_line, token_column); }
     /*EXPRESSÕES RELACIONAIS*/
     | expr EE expr   { $$ = verificar_binaria_numerica($1, $3, "==", token_line, token_column); }
     | expr NE expr   { $$ = verificar_binaria_numerica($1, $3, "!=", token_line, token_column);}
     | expr LT expr   { $$ = verificar_binaria_numerica($1, $3, "<", token_line, token_column); }
     | expr GT expr   { $$ = verificar_binaria_numerica($1, $3, ">", token_line, token_column); }
     | expr LE expr   { $$ = verificar_binaria_numerica($1, $3, "<=", token_line, token_column); }
     | expr GE expr   { $$ = verificar_binaria_numerica($1, $3, ">=", token_line, token_column); }
     /* EXPRESSOES ARITMETICAS:
        '+', '-', '*', '/': aceitam int/float e promovem para float se houver operando float.
        '%': aceita exclusivamente operandos int.
        $1 representa o tipo sintetizado do operando esquerdo e $3 o do operando direito. */
     | expr PLUS expr  { $$ = verificar_aritmetica($1, $3, "+", token_line, token_column); }
     | expr MINUS expr { $$ = verificar_aritmetica($1, $3, "-", token_line, token_column); }
     | expr MULT expr  { $$ = verificar_aritmetica($1, $3, "*", token_line, token_column); }
     | expr DIV expr   { $$ = verificar_aritmetica($1, $3, "/", token_line, token_column); }
     | expr MOD expr   { $$ = verificar_aritmetica($1, $3, "%", token_line, token_column); }
     /* Operadores unarios: tem a MAIOR precedencia da gramatica.
        %prec UMINUS faz o '-' unario usar a precedencia de UMINUS e nao a do '-' binario */
     | NOT expr                 { $$ = verificar_not($2, token_line, token_column); }
     | MINUS expr %prec UMINUS  { $$ = verificar_menos_unario($2, token_line, token_column); }
     /* Parenteses */
     | OPEN_PARENTHESES expr CLOSE_PARENTHESES { $$ = $2; }
     /* Valores que podem ser substituidos nas expressões*/
     | operando { $$ = $1; }
     ;

/* 'type' sintetiza o codigo do tipo para ser herdado por 'decl' e 'list_decl' */
type : INT   { $$ = TIPO_INT; }
     | FLOAT { $$ = TIPO_FLOAT; }
     ;

%%