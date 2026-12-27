# Correr testes pgTAP via MCP (`execute_sql`)

O `execute_sql` do MCP Supabase só devolve o resultado da última instrução, e um ficheiro `begin; ... rollback;` não devolve as linhas TAP. Técnica usada (sem mudar a lógica dos testes):

1. Ativar `pgtap` à parte: `create extension if not exists pgtap with schema extensions;`
2. Tirar do ficheiro de teste o `begin;`, o `create extension` e o `select * from finish(); rollback;` finais.
3. No início, criar uma tabela temporária acessível ao papel `authenticated`:
   `create temp table r(id serial, t text); grant all on r to public; grant all on sequence r_id_seq to public;`
4. Prefixar o `select plan(` e cada asserção pgTAP com `insert into pg_temp.r(t)`. Os testes atuais usam `is(`, `isnt(`, `ok(`, `throws_ok(`, `lives_ok(` e `matches(`. O padrão abaixo cobre também outras asserções comuns (`imatches`, `doesnt_match`, `alike`, `unalike`, `cmp_ok`, `results_eq`, `set_eq`, `bag_eq`, `is_empty`, `isnt_empty`, `row_eq`, `pass`, `fail`).
5. Acrescentar `insert into pg_temp.r(t) select * from finish();`
6. Terminar com um bloco `do` que agrega `r` e faz `raise exception` com o TAP completo. O erro devolve a saída e desfaz tudo (equivale ao `rollback`).

Exemplo de transformação com sed:
```
A='plan|is|isnt|ok|throws_ok|lives_ok|matches|imatches|doesnt_match|doesnt_imatch|alike|unalike|cmp_ok|results_eq|results_ne|set_eq|bag_eq|is_empty|isnt_empty|row_eq|pass|fail'
sed -e '1,2d' -e '/^select \* from finish();$/,$d' \
    -E -e "s/^select ($A)\(/insert into pg_temp.r(t) select \1(/" teste.sql
```

## Verificação obrigatória

Antes de confiar no resultado, confirma que nenhuma asserção ficou de fora:

- A saída tem de começar por `1..N` e ter exatamente N linhas `ok`, sem `not ok` nem avisos do `finish()` (por exemplo "Looks like you planned N tests but ran M").
- Exceção: a asserção a seguir a um `select todo(...)` é um defeito conhecido e sai como `not ok ... # TODO`. O `todo(` não é uma asserção e não leva prefixo.
- Se aparecer uma asserção nova nos testes, lista as funções usadas e acrescenta-as ao padrão:
  `grep -ohE "^select [a-z_]+\(" backend/supabase/tests/*.test.sql | sort | uniq -c`

Uma asserção que o sed não prefixe corre na mesma e conta para o `finish()`, que por isso não dá falta dela (só avisa se ela falhar). A sua linha `ok`/`not ok` perde-se. Por isso a contagem das linhas `ok` contra o `1..N` é o único controlo fiável.

O caminho oficial continua a ser `supabase db reset && supabase test db`.
