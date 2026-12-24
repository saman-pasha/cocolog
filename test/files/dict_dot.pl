%% Functional notation on dicts, as swipl 9.0.4's load expands it (its
%% boot/expand.pl and boot/dicts.pl): each `Left.Right' of a goal is a call
%% of `.'/3 put before the goal, one of a head at the start of the body, one
%% inside a meta-argument inside it; what `.'/3 does with a key, get/1,2,
%% put/1,2, a path, a list, a function of the program's own (`:=') and its
%% errors.
:- set_prolog_flag(double_quotes, codes).

a1(D, X) :- X = D.key.
a2(D, X) :- X = D.put(k, 1).put(_{b:2}).b.
a3(D, D.key).
a4(D.a, D.b) :- foo(D).
a5(D.a).
a6(D, X) :- foo(D.a, D.b), bar(X).
a7(A, B) :- ( A.a > 1 -> B = A.b ; B = A.c ).
a8(D, X) :- \+ D.a = 1, X = 1.
a9(D, L) :- findall(X, member(X, D.items), L).
a10(D, L) :- findall(X.a, member(X, D.l), L).
a11(D) :- forall(member(X, D), bar(X.a)).
a12(D, X) :- X is D.a + D.b * 2.
a13(D, X) :- maplist(foo(D.a), X).
a14(D, X) :- catch(foo(D.a), _, bar(D.b)), X = 1.
a15(D, X) :- X = f(D.a, [D.b|D.c]).
a16(D, K, X) :- X = D.K.
a17(D) :- D.a.
a18(D) :- call(D.a), once(foo(D.b)), ignore(bar(D.c)).
a19(A), A.a > 1 => foo(A.b).
a20(A, B) => B = A.a.
a21(D, S) :- setof(X, member(X, D.a), S).
a22(D, S) :- setof(X, Y^member(X-Y, D.a), S).
a23(D) :- lists:append(D.a, D.b, _).
a24(D, X) :- X = D.a, !, foo(D.b).
a25(D) :- assertz(foo(D.a)).
a26(D) :- assertz((foo(X) :- X = D.a)).
a27(D) :- foo(D.a, D.a).
a28(D) :- D.a == 1, D.b.c > D.d(D.e).
a29(D) :- D = x{a:D.b}.
a30(D) :- foo(D.a) *-> true ; bar(D.b).
a31(D) :- $(foo(D.a)).
a32(X) :- X = {a.b}.
g1(D) --> [D.a].
g2(D) --> foo(D.a), { bar(D.b) }, "x", [D.c], !.
g3(D.a) --> [z].
g4(D), [D.a] --> [z].
point_new(X, Y, point{x:X, y:Y}).
M.mul(F) := point{x:X, y:Y} :- X is M.x*F, Y is M.y*F.
M.len2() := L :- L is M.x*M.x + M.y*M.y.
M.dbl() := M.x.
_.zero() := 0.

shown([a1/2, a2/2, a3/2, a4/2, a5/1, a6/2, a7/2, a8/2, a9/2, a10/2, a11/1, a12/2, a13/2, a14/2, a15/2, a16/3, a17/1, a18/1,
       a21/2, a22/2, a23/1, a24/2, a25/1, a26/1, a27/1, a28/1, a29/1, a30/1, a31/1, a32/1, g1/3, g2/3, g3/3, g4/3,
       mul/3, len2/2, dbl/2, zero/2]).
show(N/A) :- functor(H, N, A), forall(clause(H, B), \+ \+ ( numbervars(H-B, 0, _), writeq((H :- B)), nl )).

%% a goal typed at a toplevel is expanded; so each is read and expanded here
r(T) :-
    term_to_atom(G-V, T), expand_goal(G, G1),
    catch(( findall(V, call(G1), L), E = L ), error(F, C), ( E = err(F, W), ctx(C, W) )),
    \+ \+ ( numbervars(E, 0, _), write(T), nl, write('    '), print(E), nl ).
ctx(C, -) :- var(C), !.
ctx(context(P, _), P).

x(T) :- term_to_atom(C, T), expand_term(C, X), \+ \+ ( numbervars(X, 0, _), writeq(X), nl ).

main :-
    shown(L), forall(member(P, L), show(P)), listing([a7/2, a19/1, a20/2]),
    forall(member(T,
      [ '(D=_{a:1,b:_{c:2}}, X=D.b.c)-X', '(D=_{a:1}, X=D.zz)-X', '(D=_{a:1}, X=D.get(zz))-X',
        '(D=_{a:1}, X=D.get(zz,def))-X', '(D=_{a:1}, X=D.get(a,def))-X', '(D=_{a:1,b:_{c:2}}, X=D.get(b/c))-X',
        '(D=_{a:1,b:_{c:2}}, X=D.get(b/d))-X', '(D=_{a:1,b:_{c:2}}, X=D.get(b/d,def))-X',
        '(D=_{a:1,b:_{c:2}}, X=D.K)-(K-X)', '(D=_{a:1}, X=D.get(K))-(K-X)', '(D=_{a:1}, X=D.put(b,2))-X',
        '(D=_{a:1}, X=D.put(b/c,2))-X', '(D=_{a:1,b:_{c:2,d:3}}, X=D.put(b/c,9))-X', '(D=_{a:1}, X=D.put(a/b/c,9))-X',
        '(D=_{a:1}, X=D.put(_,9))-X', '(D=_{a:1}, X=D.put(_{b:2}))-X', '(D=_{a:1}, X=D.put([b=2]))-X',
        '(D=_{a:1}, X=D.put(foo))-X', '(D=foo, X=D.a)-X', '(X=_.a)-X', '(X=x{1:a}.1)-X', '(X=x{a:1}.f(x))-X', '(X=x{a:1}.f())-X',
        '(D=[a=1,b=2], X=D.a)-X', '(D=[a=1,b=2], X=D.c)-X', '(D=[a=1], X=D.get(a))-X', '(D=[a=1], X=D.foo(c))-X',
        '(D=[a,b], X=D.a)-X', '(D=[], X=D.a)-X', '(D=f(x), X=D.a)-X', '(X=a.b)-X', '(X=x{a:1}.a.b)-X',
        '(point_new(3,4,P), X=P.mul(2), Y=X.len2(), Z=X.dbl(), W=X.zero())-(X/Y/Z/W)',
        '(D=_{a:1}, findall(X, member(X,[D.a, D.put(b,2)]), L))-L', '(D=_{a:1}, forall(member(X,[D]), X.a == 1))-y',
        'phrase(g1(_{a:q}), [q])-y', 'phrase(g4(_{a:q}), [z], R)-R', '\'.\'(x{a:1},a,X)-X', 'a21(_{a:[2,1,2]},S)-S', 'a19(_{b:1})-y' ]),
      r(T)),
    forall(member(T,
      [ '(foo(X) :- bar(X.a))', 'foo(X.a)', 'X.f(Y) := Z', 'X.f(Y) := Z.y :- foo(Z)', 'm:X.f() := Z.y', '(:- foo(X.a))',
        '(a:-m:foo(X.a))', '(m:a:-foo(X.a))', '[(a :- X.a = 1), b(X.c)]', 'a := b' ]), x(T)),
    term_to_atom(R, '(foo(X.a) --> [X.a], bar(X.b))'), dcg_translate_rule(R, C), numbervars(C, 0, _), writeq(C), nl.
foo(1).
bar(_).
foo(_, _).

:- X = _{a:1}, Y = X.a, print(directive(Y)), nl.
:- print(x{a:1}.a), nl.
:- initialization((X = _{a:2}, print(init(X.a)), nl)).
:- initialization(main).
