-- após o teste "10€/3: diferença máxima de 1 cêntimo"
select is((select amount_cents from expense_shares
            where expense_id = (select v from ids where k = 'e1')
              and user_id = '00000000-0000-0000-0000-00000000000a'), 334::bigint,
  'Cêntimo do resto vai para quem pagou');

-- no fim, antes de finish()
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select is(my_balance('11111111-1111-1111-1111-111111111111'), -333::bigint,
  'my_balance de C correto mesmo sem flag');

select pg_temp.login('00000000-0000-0000-0000-00000000000d');
select is(my_balance('11111111-1111-1111-1111-111111111111'), null,
  'Estranho não obtém saldo');
