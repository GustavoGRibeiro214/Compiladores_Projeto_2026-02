
%{
#include <stdio.h>

int yylex(void);
void yyerror(const char *s);

%}

%token INT FLOAT ID INT_NUMBER FLOAT_NUMBER
%token IF ELSE WHILE PRINT READ
%token PLUS MINUS MULT DIV MOD
%token ATTRIBUTION AND OR NOT
%token GT LT GE LE EE NE
%token SEMI COMMA
%token OPEN_PARENTHESES CLOSE_PARENTHESES
%token OPEN_BRACES CLOSE_BRACES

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



/* Declaracoes e atribuições */

decl : type ID list_decl SEMI
     ;

/* Lista de declaracao: permite varias variaveis e/ou inicializacao na mesma declaracao. EX: int x, y = 2, z; */

list_decl : /* vazio */
          | ATTRIBUTION expr
          | ATTRIBUTION expr COMMA ID list_decl
          | COMMA ID list_decl
          ;

atrib : ID ATTRIBUTION expr SEMI
      ;

/* Valores usados nas atribuicoes e expressões*/

operando : ID 
	 | INT_NUMBER 
	 | FLOAT_NUMBER 
	 ;


/* Condicionais IF e ELSE
   O corpo do if/else e qualquer "comando": com chaves (bloco_sep) ou sem.
   "else if" nao precisa de regra propria: o comando apos o ELSE pode ser
   outro cond. */

cond : IF OPEN_PARENTHESES expr CLOSE_PARENTHESES comando %prec IFX
     | IF OPEN_PARENTHESES expr CLOSE_PARENTHESES comando ELSE comando
     ;


/* Loop while */
/* Semelhante ao IF/ELSE permite o uso com chaves "{ }" e/ou sem, seguindo a mesma logica */
loop : WHILE OPEN_PARENTHESES expr CLOSE_PARENTHESES comando
     ;

/* Print precisa obrigatoriamente de um argumento*/

print : PRINT OPEN_PARENTHESES expr CLOSE_PARENTHESES SEMI
      ;

/* Read */
/* Uso obrigatorio de algum parametro para a leitura*/
read : READ OPEN_PARENTHESES ID CLOSE_PARENTHESES SEMI
     ;

/* bloco de chaves separado */

bloco_sep : OPEN_BRACES bloco CLOSE_BRACES
          ;

/*EXPRESSÕES*/
expr : expr OR expr /* Operadores Logicos AND/OR*/
     | expr AND expr
     /*EXPRESSÕES RELACIONAIS*/
     | expr EE expr
     | expr NE expr
     | expr LT expr
     | expr GT expr
     | expr LE expr
     | expr GE expr
     /*EXPRESSÕES ARITMETICAS*/
     | expr PLUS expr
     | expr MINUS expr
     | expr MULT expr
     | expr DIV expr
     | expr MOD expr
     /* Operadores unarios: tem a MAIOR precedencia da gramatica.
        %prec UMINUS faz o '-' unario usar a precedencia de UMINUS e nao a do '-' binario */
     | NOT expr
     | MINUS expr %prec UMINUS
     /* Parenteses */
     | OPEN_PARENTHESES expr CLOSE_PARENTHESES
     /* Valores que podem ser substituidos nas expressões*/
     | operando ;

type : INT | FLOAT
     ;

%%
