%  OP/3 AND CURRENT_OP/3 WITH A MODULE ON THE NAME (5.3.1, swipl's), as goals: one, one a list holds,
%  a list's own, one that is no atom or no name; and the operators another module's qualifier names.
%  By swipl and by cocolog; through 5.3.0 type_error(list, user:foo).
t(G) :- ( catch(G, E, (\+ \+ ( numbervars(E, 0, _), print(E) ), nl)) -> write(yes) ; write(no) ), nl.
main :- t(op(700,xfx,user:foo)), t(op(700,xfx,user:[f1,f2])), t(op(700,xfx,[user:f3,m9:f4])), t(op(700, xfx, _:f5)), t(op(700, xfx, 1:f5)), t(op(700,xfx,m9:1)), t(op(700,xfx,a:b:c)),
  t(op(700,xfx,user:_)), t(op(700,xfx,[user:_])), t(op(700,xfx,[a:[b]])), t(op(700, xfx, m9:foo9)), t(op(700,xfx,user:(','))), t(op(700, xfx, m9:[])), t(op(700, xfx, [])),
  t(current_op(_,_,m9:foo9)), t(current_op(_,_,user:foo)), t(current_op(_,_,foo)), t(current_op(P,_,m10:foo)), t(current_op(P,xfx,m10:is)), t(current_op(P,xfx,_:is)), t(current_op(P,xfx,1:is)), t(current_op(P,xfx,a:1)),
  t((current_op(700,xfx,M:foo), ( var(M) -> print(var) ; print(M) ), nl)), t(current_op(700, xfx, a:b:is)), t(current_op(_,_,f4)), t(m9:op(700,xfx,f6)), t(current_op(_,_,f6)).
