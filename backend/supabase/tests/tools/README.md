# Correr testes pgTAP via MCP (`execute_sql`)

O `execute_sql` do MCP Supabase só devolve o resultado da última instrução, e um ficheiro `begin; ... rollback;` não devolve as linhas TAP. Técnica usada (sem mudar a lógica dos testes):

1. Ativar `pgtap` à parte: `create extension if not exists pgtap with schema extensions;`
2. Tirar do ficheiro de teste o `begin;`, o `create extension` e o `select * from finish(); rollback;` finais.
3. No início, criar uma tabela temporária acessível ao papel `authenticated`:
   `create temp table r(id serial, t text); grant all on r to public; grant all on sequence r_id_seq to public;`
4. Prefixar cada asserção (`select is(`, `ok(`, `throws_ok(`, `lives_ok(`) com `insert into pg_temp.r(t)`.
5. Acrescentar `insert into pg_temp.r(t) select * from finish();`
6. Terminar com um bloco `do` que agrega `r` e faz `raise exception` com o TAP completo. O erro devolve a saída e desfaz tudo (equivale ao `rollback`).

Exemplo de transformação com sed:
```
sed -e '1,2d' -e '/^select \* from finish();$/,$d' \
    -E -e 's/^select (is|ok|throws_ok|lives_ok)\(/insert into pg_temp.r(t) select \1(/' teste.sql
```

O caminho oficial continua a ser `supabase db reset && supabase test db`.
