%% library(tensor_expr) -- tensor expressions over library(torch)
%%
%% An expression names a tensor; a DCG, expr//2, turns it into the LIST OF
%% TENSOR GOALS it stands for, one per node in dependency order with fresh
%% variables for the results, and `:=' runs that list and frees every result
%% but the last. The list is the same under tensor_execution(torch, eager) and
%% tensor_execution(torch, graph): eager computes each goal as it runs, graph records
%% a node and computes at the first read, and the grammar cannot tell which.
%%
%%     L := mean((X matmul W + B - Y) ^ 2.0)
%%
%% THE OPERATORS COME WITH THE LIBRARY. cocolog's reader applies op/3 to the
%% file it is reading, and use_module lends a library's `:- op' directives to
%% the file that names it as the directive runs -- so a file that writes
%% expressions declares nothing: after
%%
%%     :- use_module(library(tensor_expr)).
%%
%% `:=', `::=', `matmul' and the prefix forms below read from the next line
%% on. (Every tensor program used to open with those three declared again,
%% because the lend is newer than they are.) A file may still add its own,
%% before its first clause: `:- op(200, fy, softmax).' lets it write
%% `softmax X'. The functional forms `relu(X)', `mean(X)' need no operator.
%%
%% THE FORMS.  A FLOAT IS A NUMBER, AN INTEGER IS A HANDLE (a handle is one).
%%
%%   X matmul W             tensor_binary(matmul)     A + B  A - B  A * B  A / B   tensor_binary
%%   A + 1.5   A ^ 2.0      tensor_scalar             1.5 - A  2.0 / A  go through neg, pow -1.0
%%   - A  relu(A) sigmoid(A) tanh(A) exp(A) log(A) sqrt(A) abs(A) transpose(A)     tensor_unary
%%   mean(A) sum(A) max(A) min(A) std(A)     tensor_agg: a one-element TENSOR, so it differentiates
%%   [[1.0],[2.0]]  zeros(S) ones(S) randn(S) rand(S) full(S, V) eye(N) arange(N) randperm(N) csv(Path)  leaves
%%   reshape(A, S) cat([A, B], Dim) argmax(A, Dim) rows(A, F, T) cols(A, F, T) standardise(A, N) index_rows(A, I)
%%   parameter(A)           a fresh leaf that requires gradient, with A's values
%%   step(W, G, LR)         W - LR*G as a NEW leaf -- a function, not a `-': a step makes a parameter, not a node
%%   glorot(R, C)           randn([R, C]) scaled by sqrt(2/(R+C)); wrap it in parameter(...)
%%   loss(X, Y, W, B)       A FUNCTION THE PROGRAM DEFINED, `loss(X, Y, W, B) ::= mean((X matmul W + B - Y) ^ 2.0)':
%%                          a clause, Head ::= Body, used by name in any expression (`::=' is lent with the rest)
%%
%% AND THE COMPOSITES, each a helper goal that reads the shapes it needs when it runs:
%%
%%   softmax(A) log_softmax(A)     row-wise, over the last dimension
%%   layer_norm(A)                 row-wise, no affine; write `layer_norm(A) * G + B' for one
%%   gelu(A)                       the tanh approximation
%%   row_sum(A) row_mean(A)        [N, D] -> [N, 1]
%%   mean_rows(A, L)               [N*L, D] -> [N, D]: every L consecutive rows averaged into one
%%   conv2d(A, K, Shifts)          A is [N*H*W, Cin] PIXELS AS ROWS, channels last; K is [9*Cin, Cout], the
%%                                 nine 3x3 taps stacked; Shifts from shifts(H, W, Shifts). Zero padding, same size.
%%   pool2(A, P)  up2(A, U)        2x2 average pooling and nearest upsampling, with pool_matrix/3 and up_matrix/3
%%   taps(N, H, W, Taps)           THE SAME CONVOLUTION BY GATHER: Taps from taps/4 in place of Shifts, an index per
%%                                 pixel per tap instead of a [H*W, H*W] matrix, for pictures the matrices cannot fit;
%%                                 pool_taps/4 and up_taps/4 likewise for pool2 and up2. N is the pictures in the batch.
%%   cross_entropy(Logits, OneHot) bce(P, Y)  mse(P, Y)     each a one-element tensor, the mean over rows
%%
%% AND THE ANSWERS -- the forms that ask about a tensor rather than make one.
%% They stand OUTERMOST on the right of `:=', and what they answer is a
%% Prolog term, never freed: answer//2 is their grammar, beside expr//2.
%%
%%   L := list(E)              tensor_to_list        V := item(E)          tensor_item
%%   S := shape(E)             tensor_shape          V := reduce(mean, E)  tensor_reduce: sum mean max min std, a NUMBER
%%   Gs := grad(E, Ps)         tensor_grad: Ps a list of parameter handles, Gs one gradient each
%%   Tr-Te := split(E, N)      tensor_train_test     T := force(E)         tensor_force, and the handle
%%   S := stats                tensor_graph_stats    Ps := params(Name)    params_load: the list saved under Name, as parameters
%%
%% Freeing is the one thing left as a goal: tensor_free/1 and free_all/1 for
%% the handles a program NAMED; the intermediates inside an expression are
%% freed by `:=' itself.
%%
%% AND A PROCEDURE -- a DCG rule whose body is `Var = Expr' bindings, each
%% run through `:=', and whose output list is EVERY TENSOR MADE INSIDE:
%%
%%     step(X, Y, W, B, LR, W2, B2, Loss) -->
%%         L = loss(X, Y, W, B),
%%         Loss = item(L),
%%         [GW, GB] = grad(L, [W, B]),
%%         W2 = step(W, GW, LR),
%%         B2 = step(B, GB, LR).
%%
%%     exec(step(X, Y, W, B, LR, W2, B2, Loss))
%%
%% The reader translates the rule as it translates any grammar: `V = E' is
%% the nonterminal =//2, this library's, which binds V through `:=' and emits
%% the handles it made; a procedure called inside another threads its
%% temporaries up to the caller; a plain goal goes in braces, { format(...) }.
%% exec/1 runs the rule and frees every emitted handle the head does not
%% return: L, GW and GB here; W2 and B2 are returned, X, Y, W and B came in
%% -- and an input is never read as a handle the rule made, so LR, or any
%% count or index in a head, keeps nothing alive by coincidence of number.
%% No directive, no operator, nothing to declare -- `-->' is the reader's own.
%%
%% INSIDE A RULE the module's predicates and this library's are nonterminals
%% too, usable without braces: seed (the selected backend's), torch_seed,
%% tensor_execution (one, two or three arguments: the mode, the backend and
%% the mode, or those and the device -- torch | tensorflow, eager | graph,
%% cpu | cuda | auto -- to SET; to ask the mode inside a rule write it in
%% braces, `{ tensor_execution(M) }', since the nonterminal with its argument
%% unbound has the shape of the module's own tensor_execution/3), torch_device,
%% torch_cuda_available, torch_cuda_count, torch_current_device; model_new,
%% model_set_params, model_params, model_spec, model_save, model_load,
%% model_free, model_train, model_evaluate, model_predict; params_save,
%% params_load, one_hot, accuracy, block_mask, causal_mask, shifts,
%% pool_matrix, up_matrix. The ones that answer a tensor -- model_predict,
%% params_load, one_hot, the masks and matrices -- emit it, so exec/1 frees
%% it unless the head returns it. Any other goal goes in braces, and so does
%% a plain unification, since `=' in a rule is the binding.
%%
%% TWO BACKENDS, ONE GRAMMAR. The goals this grammar emits are the tensor_*
%% predicates, and those have two implementations behind
%% tensor_execution(Backend, Mode): libtorch, and -- with library(tensorflow)
%% built -- TensorFlow's C library, where a closure is
%% compiled once into a TensorFlow function and the gradient is
%% TF_AddGradients inside it, under either mode. An expression, a
%% procedure, a tutorial written in them runs on either library, under
%% either path, from one file: the backend is set from outside and the file
%% never names it -- tensor_execution(Mode) moves the path and keeps the
%% library, and tensor_execution(Backend, Mode, cpu | cuda | auto) names the
%% device too, on either library: cuda where there is none runs on the CPU,
%% with a notice.
%%
%% THE ONE DISCIPLINE: a rule frees nothing by hand. What it made is in its
%% list and exec/1 frees it once; a tensor_free inside would free it twice,
%% and a slot freed early may already be somebody else's. So tensor_free,
%% free_all, adam_step and sgd_step -- which free what they are given -- are
%% not nonterminals: a loop that steps an optimiser is a predicate, as the
%% fit loops of tutorials 32 to 41 are, and its forward pass a procedure.
%% The same discipline names where PARAMETERS are made: in that predicate,
%% in braces -- `{ parameters(Ps0), fit(..., Ps0, Ps) }' -- never as
%% `W0 = parameter(...)' bindings in the rule, since the rule would emit
%% W0, the optimiser's first step would free it, and exec/1 would free it
%% a second time at the end: the goal fails after its last print, and a
%% store it meant to save into is never committed.
%%
%% THE PREDICATES: sgd_step/4, adam_init/2,3, adam_step/6, params_save/2,
%% params_load/2, one_hot/3, block_mask/3, causal_mask/3, shifts/3,
%% pool_matrix/3, up_matrix/3, accuracy/3, free_all/1 -- documented at each.

:- use_module(library(torch)).

:- op(700, xfx, :=).
:- op(700, xfx, ::=).
:- op(400, yfx, matmul).
:- op(200, fy, relu).
:- op(200, fy, sigmoid).
:- op(200, fy, tanh).
:- op(200, fy, exp).
:- op(200, fy, log).
:- op(200, fy, sqrt).
:- op(200, fy, abs).
:- op(200, fy, transpose).
:- op(200, fy, mean).
:- op(200, fy, sum).
:- op(200, fy, max).
:- op(200, fy, min).
:- op(200, fy, std).

%% ---- the grammar -------------------------------------------------------------
%% At grammar time a compound's result is still a VARIABLE -- its goal has not
%% run -- so the one test made here is float or not: a float is a number, and
%% anything else on a tensor's side of an operator is a tensor.

expr(V, _) --> { var(V) }, !, { throw(error(instantiation_error, tensor_expression)) }.
expr(T, T) --> { integer(T) }, !.
expr(N, N) --> { float(N) }, !.
expr(L, T) --> { is_list(L) }, !, [tensor_from_list(L, T)].
expr(A matmul B, T) --> !, expr(A, TA), expr(B, TB),
    { '$te_tensor_only'(A matmul B, TA), '$te_tensor_only'(A matmul B, TB) },
    [tensor_binary(matmul, TA, TB, T)].
expr(A + B, T) --> !, '$te_binary'(add, A, B, T).
expr(A - B, T) --> !, '$te_binary'(sub, A, B, T).
expr(A * B, T) --> !, '$te_binary'(mul, A, B, T).
expr(A / B, T) --> !, '$te_binary'(div, A, B, T).
expr(A ^ B, T) --> !, '$te_binary'(pow, A, B, T).
expr(- A, T)         --> !, '$te_unary'(neg, A, T).
expr(relu A, T)      --> !, '$te_unary'(relu, A, T).
expr(sigmoid A, T)   --> !, '$te_unary'(sigmoid, A, T).
expr(tanh A, T)      --> !, '$te_unary'(tanh, A, T).
expr(exp A, T)       --> !, '$te_unary'(exp, A, T).
expr(log A, T)       --> !, '$te_unary'(log, A, T).
expr(sqrt A, T)      --> !, '$te_unary'(sqrt, A, T).
expr(abs A, T)       --> !, '$te_unary'(abs, A, T).
expr(transpose A, T) --> !, '$te_unary'(transpose, A, T).
expr(mean A, T) --> !, '$te_agg'(mean, A, T).
expr(sum A, T)  --> !, '$te_agg'(sum, A, T).
expr(max A, T)  --> !, '$te_agg'(max, A, T).
expr(min A, T)  --> !, '$te_agg'(min, A, T).
expr(std A, T)  --> !, '$te_agg'(std, A, T).
expr(zeros(S), T)   --> !, [tensor_new(S, zeros, T)].
expr(ones(S), T)    --> !, [tensor_new(S, ones, T)].
expr(randn(S), T)   --> !, [tensor_new(S, randn, T)].
expr(rand(S), T)    --> !, [tensor_new(S, rand, T)].
expr(eye(N), T)     --> !, [tensor_eye(N, T)].
expr(arange(N), T)  --> !, [tensor_arange(N, T)].
expr(randperm(N), T) --> !, [tensor_randperm(N, T)].
expr(csv(Path), T)   --> !, [tensor_load_csv(Path, T)].
expr(full(S, V), T) --> !, [tensor_full(S, V, T)].
expr(glorot(R, C), T) --> !, { S is sqrt(2.0 / (R + C)) }, [tensor_new([R, C], randn, T0), tensor_scalar(mul, T0, S, T)].
expr(reshape(A, S), T)     --> !, expr(A, TA), [tensor_reshape(TA, S, T)].
expr(argmax(A, Dim), T)    --> !, expr(A, TA), [tensor_argmax(TA, Dim, T)].
expr(rows(A, From, To), T) --> !, expr(A, TA), [tensor_rows(TA, From, To, T)].
expr(cols(A, From, To), T) --> !, expr(A, TA), [tensor_cols(TA, From, To, T)].
expr(standardise(A, N), T) --> !, expr(A, TA), [tensor_standardise(TA, N, T)].
expr(index_rows(A, I), T)  --> !, expr(A, TA), expr(I, TI), [tensor_index_rows(TA, TI, T)].
expr(cat(Es, Dim), T)      --> !, '$te_exprs'(Es, Ts), [tensor_cat(Ts, Dim, T)].
expr(parameter(A), T)      --> !, expr(A, TA), [tensor_parameter(TA, T)].
expr(step(W, G, LR), T)    --> !, expr(W, TW), expr(G, TG), [tensor_step(TW, TG, LR, T)].
expr(softmax(A), T)        --> !, expr(A, TA), ['$te_softmax'(TA, T)].
expr(log_softmax(A), T)    --> !, expr(A, TA), ['$te_log_softmax'(TA, T)].
expr(layer_norm(A), T)     --> !, expr(A, TA), ['$te_layer_norm'(TA, T)].
expr(gelu(A), T)           --> !, expr(A, TA), ['$te_gelu'(TA, T)].
expr(row_sum(A), T)        --> !, expr(A, TA), ['$te_row_sum'(TA, T)].
expr(row_mean(A), T)       --> !, expr(A, TA), ['$te_row_mean'(TA, T)].
expr(mean_rows(A, L), T)   --> !, expr(A, TA), ['$te_mean_rows'(TA, L, T)].
expr(conv2d(A, K, Sh), T)  --> !, expr(A, TA), expr(K, TK), ['$te_conv2d'(TA, TK, Sh, T)].
expr(pool2(A, P), T)       --> !, expr(A, TA), ['$te_pixels'(TA, P, T)].
expr(up2(A, U), T)         --> !, expr(A, TA), ['$te_pixels'(TA, U, T)].
expr(cross_entropy(A, Y), T) --> !, expr(A, TA), expr(Y, TY), ['$te_cross_entropy'(TA, TY, T)].
expr(bce(A, Y), T)         --> !, expr(A, TA), expr(Y, TY), ['$te_bce'(TA, TY, T)].
expr(mse(A, Y), T)         --> !, expr(A, TA), expr(Y, TY), ['$te_mse'(TA, TY, T)].
%% THE GRAMMAR IS AN EXTENSION POINT, and says so as library(httpd) says that
%% httpd_page/3 is one: with a clause that fails. cocolint reads `H :- fail.'
%% in a library as a declared hook, so a file's own expr//2 clause --
%% lesson 39's `expr(double(A), T)' -- is the use it was written for, not an
%% N1 collision. It costs a call no clause above took one inference.
expr(_, _, _, _) :- fail.
%% A DEFINED FUNCTION: a clause `Head ::= Body' in the program, Head a term
%% with variables, Body an expression in them. Used by name inside any
%% expression; the grammar looks the definition up and expands the body.
%% A file may also extend expr//2 with clauses of its own, in the DCG's own
%% syntax -- there is no catch-all here to stand in their way; an expression
%% nothing matches FAILS, and `:=' turns that into the domain error.
expr(E, T) --> { nonvar(E), clause(E ::= Body, true) }, !, expr(Body, T).

'$te_exprs'([], []) --> [].
'$te_exprs'([E|Es], [T|Ts]) --> expr(E, T), '$te_exprs'(Es, Ts).

%% A number meeting a tensor is tensor_scalar; two numbers are arithmetic;
%% two tensors are tensor_binary. A number on the LEFT of `-' or `/' has no
%% tensor_scalar shape, so it goes through neg, or through pow -1.0.
'$te_binary'(Op, A, B, T) --> expr(A, TA), expr(B, TB), '$te_combine'(Op, TA, TB, T).
'$te_combine'(Op, A, B, T) --> { float(A), float(B) }, !, { '$te_arith'(Op, A, B, T) }.
'$te_combine'(Op, A, B, T) --> { float(B) }, !, [tensor_scalar(Op, A, B, T)].
'$te_combine'(Op, A, B, T) --> { float(A) }, !, '$te_scalar_left'(Op, A, B, T).
'$te_combine'(Op, A, B, T) --> [tensor_binary(Op, A, B, T)].
'$te_scalar_left'(add, A, B, T) --> !, [tensor_scalar(add, B, A, T)].
'$te_scalar_left'(mul, A, B, T) --> !, [tensor_scalar(mul, B, A, T)].
'$te_scalar_left'(sub, A, B, T) --> !, [tensor_unary(neg, B, N), tensor_scalar(add, N, A, T)].
'$te_scalar_left'(div, A, B, T) --> !, [tensor_scalar(pow, B, -1.0, R), tensor_scalar(mul, R, A, T)].
'$te_scalar_left'(pow, A, B, _) --> { throw(error(domain_error(tensor_expression, A ^ B), tensor_expression)) }.
'$te_unary'(Op, A, T) --> expr(A, TA), { '$te_tensor_only'(Op, TA) }, [tensor_unary(Op, TA, T)].
'$te_agg'(Op, A, T)   --> expr(A, TA), { '$te_tensor_only'(Op, TA) }, [tensor_agg(Op, TA, T)].
'$te_tensor_only'(E, X) :-
    ( float(X) -> throw(error(domain_error(tensor_expression, E), tensor_expression)) ; true ).
'$te_arith'(add, A, B, C) :- C is A + B.
'$te_arith'(sub, A, B, C) :- C is A - B.
'$te_arith'(mul, A, B, C) :- C is A * B.
'$te_arith'(div, A, B, C) :- C is A / B.
'$te_arith'(pow, A, B, C) :- C is A ** B.

%% ---- the answers: what asks about a tensor ------------------------------------
%% answer(+Form, -Answer)//: the outermost form of a `:=' whose right side
%% asks rather than makes. The tensor it asks about is an expression, run
%% first; the answer is a term, and the driver leaves it alone.

answer(list(A), L)         --> expr(A, TA), [tensor_to_list(TA, L)].
answer(item(A), V)         --> expr(A, TA), [tensor_item(TA, V)].
answer(shape(A), S)        --> expr(A, TA), [tensor_shape(TA, S)].
answer(reduce(Op, A), V)   --> expr(A, TA), [tensor_reduce(Op, TA, V)].
answer(grad(A, Ps), Gs)    --> expr(A, TA), [tensor_grad(TA, Ps, Gs)].
answer(split(A, N), Tr-Te) --> expr(A, TA), [tensor_train_test(TA, N, Tr, Te)].
answer(force(A), T)        --> expr(A, T), [tensor_force(T)].
answer(stats, S)           --> [tensor_graph_stats(S)].
answer(params(Name), Ps)   --> [params_load(Name, Ps)].          % the list saved under Name, as parameters

'$te_answer_goal'(tensor_to_list). '$te_answer_goal'(tensor_item). '$te_answer_goal'(tensor_shape).
'$te_answer_goal'(tensor_reduce).  '$te_answer_goal'(tensor_grad). '$te_answer_goal'(tensor_train_test).
'$te_answer_goal'(tensor_force).   '$te_answer_goal'(tensor_graph_stats). '$te_answer_goal'(params_load).

%% ---- the driver ----------------------------------------------------------------
%% T := Expr: make the tensor Expr names -- or, when Expr is an answer form,
%% answer it -- and free every intermediate. Every goal the grammar emits
%% ends in its result, which is how the driver knows what it made; a handle
%% that came IN is never freed, and neither is an answer.

T := Expr :-
    (   '$te_answer_form'(Expr) -> phrase(answer(Expr, T), Goals)
    ;   phrase(expr(Expr, T), Goals) -> true
    ;   throw(error(domain_error(tensor_expression, Expr), tensor_expression)) ), !,
    '$te_run'(Goals),
    forall(( member(G, Goals), G =.. [F|Args], \+ '$te_answer_goal'(F),
             append(_, [R], Args), integer(R), R \== T ),
           tensor_free(R)).
'$te_answer_form'(E) :- nonvar(E), ( E = stats -> true ; E =.. [F|_], memberchk(F, [list, item, shape, reduce, grad, split, force, params]) ).

%% ---- procedures: a DCG rule, its output the handles it made ----------------------
%% =//2 is the binding nonterminal: `V = E' in a rule body is `V := E', and
%% the integers V holds afterwards -- a handle, or a list of them from grad
%% or split -- are emitted into the rule's list.
%% What it emits: the handles of a tensor made, or of the tensors grad, split
%% and force answer -- never the integers shape, item, reduce or stats
%% answer, which only look like handles.
'='(V, E, S0, S) :-
    V := E,
    (   '$te_answer_form'(E)
    ->  ( E =.. [F|_], memberchk(F, [grad, split, force, params]) -> '$te_handles'(V, Hs) ; Hs = [] )
    ;   '$te_handles'(V, Hs) ),
    append(Hs, S, S0).

%% exec(+Goal): EXECUTE the procedure Goal names -- under whichever execution
%% path tensor_execution/1 has set, which is what the name says -- a DCG rule of that name with
%% two more arguments -- and free every handle it emitted that does not
%% come back through Goal's OUTPUTS: what was made and not returned.
%%
%% THE OUTPUTS ARE THE VARIABLES GOAL HAD BEFORE THE CALL, and only they
%% are searched for handles afterwards. A handle made during the call
%% cannot have been an input, so an integer that was bound going in is
%% never a handle the call made -- it is a hyperparameter, a count, an
%% index -- and reading it as one kept a tensor alive whenever the two
%% numbers coincided. They do, at once, in a fresh process: the first
%% handle is 1. Nothing can be freed early by this: every handle a
%% procedure hands back arrives through an output variable.
exec(Goal) :-
    term_variables(Goal, Outs),
    phrase(Goal, Made), !,
    '$te_handles'(Outs, Kept),
    forall(( member(H, Made), \+ memberchk(H, Kept) ), tensor_free(H)).

%% '$te_handles'(+Term, -Hs): every integer in Term, at any depth -- a
%% handle is an integer, and a head or an answer may hold them in lists.
'$te_handles'(T, Hs) :- '$te_handles'(T, [], Hs0), sort(Hs0, Hs).
'$te_handles'(V, Acc, Acc) :- var(V), !.
'$te_handles'(I, Acc, [I|Acc]) :- integer(I), !.
'$te_handles'(T, Acc, Hs) :- compound(T), !, T =.. [_|Args], '$te_handles_list'(Args, Acc, Hs).
'$te_handles'(_, Acc, Acc).
'$te_handles_list'([], Acc, Acc).
'$te_handles_list'([A|As], Acc, Hs) :- '$te_handles'(A, Acc, Acc1), '$te_handles_list'(As, Acc1, Hs).


'$te_run'([]).
'$te_run'([G|Gs]) :- call(G), '$te_run'(Gs).

%% free_all(+Handles): tensor_free each; a list of parameters, gradients, or
%% anything else the program is done naming.
free_all([]).
free_all([H|Hs]) :- tensor_free(H), free_all(Hs).

%% seed(+N): the seed of WHICHEVER BACKEND tensor_execution/2 has selected --
%% torch_seed/1, or tensorflow_seed/1 under tensor_execution(tensorflow, _) --
%% so a tutorial written once seeds the library it runs on.
seed(N) :- tensor_execution(B, _), ( B == tensorflow -> tensorflow_seed(N) ; torch_seed(N) ).

%% ---- the module's predicates, and this library's, as nonterminals -----------------
%% In a rule body, without braces. Those that answer a tensor emit it.
seed(N) --> { seed(N) }.
torch_seed(N) --> { torch_seed(N) }.
% cocolint: N2 -- torch's tensor_execution/3 declines a goal whose first argument is eager or graph (t_execution3), so this rule is reached
tensor_execution(M) --> { tensor_execution(M) }.
tensor_execution(B, M) --> { tensor_execution(B, M) }.
tensor_execution(B, M, D) --> { tensor_execution(B, M, D) }.     % the backend, the mode, the device: torch | tensorflow, eager | graph, cpu | cuda | auto
torch_execution(M) --> { tensor_execution(M) }.          % the old name, still answered
torch_device(D) --> { torch_device(D) }.
torch_cuda_available(A) --> { torch_cuda_available(A) }.
torch_cuda_count(N) --> { torch_cuda_count(N) }.
torch_current_device(D) --> { torch_current_device(D) }.
model_new(Spec, M) --> { model_new(Spec, M) }.
model_set_params(M, L) --> { model_set_params(M, L) }.
model_params(M, L) --> { model_params(M, L) }.
model_spec(M, S) --> { model_spec(M, S) }.
model_save(Name, M) --> { model_save(Name, M) }.
model_load(Name, M) --> { model_load(Name, M) }.
model_free(M) --> { model_free(M) }.
model_train(M, X, Y, Opts) --> { model_train(M, X, Y, Opts) }.
model_evaluate(M, X, Y, Metric, S) --> { model_evaluate(M, X, Y, Metric, S) }.
model_predict(M, X, T) --> { model_predict(M, X, T) }, [T].
params_save(Name, Ps) --> { params_save(Name, Ps) }.
params_load(Name, Ps) --> { params_load(Name, Ps) }, '$te_emit'(Ps).
one_hot(Ids, K, T) --> { one_hot(Ids, K, T) }, [T].
accuracy(Logits, Ids, Acc) --> { accuracy(Logits, Ids, Acc) }.
block_mask(N, L, M) --> { block_mask(N, L, M) }, [M].
causal_mask(N, L, M) --> { causal_mask(N, L, M) }, [M].
shifts(H, W, Ss) --> { shifts(H, W, Ss) }, '$te_emit'(Ss).
pool_matrix(H, W, P) --> { pool_matrix(H, W, P) }, [P].
up_matrix(H, W, U) --> { up_matrix(H, W, U) }, [U].
'$te_emit'(Hs, S0, S) :- append(Hs, S, S0).

%% ---- the composites --------------------------------------------------------------
%% Each reads the shape it needs when it runs -- free under the graph path,
%% where a recorded node knows its shape -- and frees its own intermediates.

'$te_last_dim'(X, D) :- tensor_shape(X, Sh), append(_, [D], Sh).

'$te_row_sum'(X, T) :- '$te_last_dim'(X, D), T := X matmul ones([D, 1]).
'$te_row_mean'(X, T) :- '$te_last_dim'(X, D), Inv is 1.0 / D, T := X matmul full([D, 1], Inv).

%% softmax over the last dimension. The shift is the tensor's largest value --
%% every row moves by the same constant, which softmax cannot see, and it
%% keeps exp from overflowing.
'$te_softmax'(X, T) :-
    '$te_last_dim'(X, D),
    M := max(X), E := exp(X - M), S := E matmul ones([D, 1]),
    T := E / S,
    free_all([M, E, S]).
'$te_log_softmax'(X, T) :-
    '$te_last_dim'(X, D),
    M := max(X), Z := X - M, S := log(exp(Z) matmul ones([D, 1])),
    T := Z - S,
    free_all([M, Z, S]).
'$te_layer_norm'(X, T) :-
    '$te_last_dim'(X, D), Inv is 1.0 / D,
    Mu := X matmul full([D, 1], Inv), C := X - Mu,
    V := (C ^ 2.0) matmul full([D, 1], Inv),
    T := C / sqrt(V + 1.0e-5),
    free_all([Mu, C, V]).
'$te_gelu'(X, T) :-
    T := X * 0.5 * (1.0 + tanh((X + (X ^ 3.0) * 0.044715) * 0.7978845608)).

%% mean_rows: [N*L, D] -> [N, D]. Through the transpose: [D, N*L] reshaped to
%% [D*N, L] averages each group of L along its row.
'$te_mean_rows'(X, L, T) :-
    tensor_shape(X, [NL, D]), N is NL // L, DN is D * N, Inv is 1.0 / L,
    T := transpose(reshape(reshape(transpose(X), [DN, L]) matmul full([L, 1], Inv), [D, N])).

%% conv2d, pixels as rows. For each of the nine taps: move the pixel axis into
%% the rows ([Cin*N, H*W]), shift it with the tap's [H*W, H*W] 0/1 matrix, move
%% it back, and multiply by the tap's [Cin, Cout] slice of the kernel; the nine
%% products are summed. Zero padding is a row of the shift matrix with no 1.
%%
%% BY GATHER, when the third argument came from taps/4: the tap is an index per
%% output pixel naming the input pixel it reads, and index_rows does the shift
%% on a copy of X with one zero row appended, which is where a tap outside the
%% picture points. Same kernel layout, same tap order, same numbers; the shift
%% matrix at 96 by 96 would be 85 million numbers a tap, the index is 9216.
'$te_conv2d'(X, K, taps(Is), T) :- !,
    tensor_shape(X, [_, Cin]),
    Xz := cat([X, zeros([1, Cin])], 0),
    '$te_gathers'(Is, 0, Xz, K, Cin, none, T),
    tensor_free(Xz).
'$te_gathers'([], _, _, _, _, Acc, Acc).
'$te_gathers'([I|Is], J, Xz, K, Cin, Acc, T) :-
    F is J * Cin, To is F + Cin,
    Y := index_rows(Xz, I) matmul rows(K, F, To),
    ( Acc == none -> Acc2 = Y ; Acc2 := Acc + Y, free_all([Acc, Y]) ),
    J1 is J + 1,
    '$te_gathers'(Is, J1, Xz, K, Cin, Acc2, T).
'$te_conv2d'(X, K, Shifts, T) :-
    tensor_shape(X, [NHW, Cin]), Shifts = [S0|_], tensor_shape(S0, [HW, _]),
    N is NHW // HW, CN is Cin * N,
    Xr := reshape(transpose(X), [CN, HW]),
    '$te_taps'(Shifts, 0, Xr, K, Cin, NHW, none, T),
    tensor_free(Xr).
'$te_taps'([], _, _, _, _, _, Acc, Acc).
'$te_taps'([S|Ss], I, Xr, K, Cin, NHW, Acc, T) :-
    F is I * Cin, To is F + Cin,
    Y := transpose(reshape(Xr matmul S, [Cin, NHW])) matmul rows(K, F, To),
    ( Acc == none -> Acc2 = Y ; Acc2 := Acc + Y, free_all([Acc, Y]) ),
    I1 is I + 1,
    '$te_taps'(Ss, I1, Xr, K, Cin, NHW, Acc2, T).

%% pool2 and up2 are the same move with a [H*W, H*W/4] or [H*W/4, H*W] matrix --
%% or, from pool_taps/4 and up_taps/4, four gathers averaged and one gather.
'$te_pixels'(X, pool([I0, I1, I2, I3]), T) :- !,
    T := (index_rows(X, I0) + index_rows(X, I1) + index_rows(X, I2) + index_rows(X, I3)) * 0.25.
'$te_pixels'(X, up(I), T) :- !,
    T := index_rows(X, I).
'$te_pixels'(X, P, T) :-
    tensor_shape(X, [NHW, C]), tensor_shape(P, [HW, HW2]),
    N is NHW // HW, CN is C * N, NHW2 is N * HW2,
    T := transpose(reshape(reshape(transpose(X), [CN, HW]) matmul P, [C, NHW2])).

'$te_cross_entropy'(Logits, OneHot, T) :-
    tensor_shape(Logits, [N|_]), NegInv is -1.0 / N,
    T := sum(OneHot * log_softmax(Logits)) * NegInv.
'$te_bce'(P, Y, T) :-
    T := - mean(Y * log(P + 1.0e-7) + (1.0 - Y) * log(1.0 - P + 1.0e-7)).
'$te_mse'(P, Y, T) :-
    T := mean((P - Y) ^ 2.0).

%% ---- the constants a program builds once and passes -----------------------------

%% shifts(+H, +W, -Shifts): the nine [H*W, H*W] tap matrices for a 3x3
%% convolution over an H by W picture, in row-major tap order (dy, dx) from
%% (-1, -1) to (1, 1). S[q, p] is 1 when output pixel p reads input pixel q.
shifts(H, W, Shifts) :-
    findall(S, ( member(DY, [-1, 0, 1]), member(DX, [-1, 0, 1]),
                 '$te_shift'(H, W, DY, DX, S) ), Shifts).
'$te_shift'(H, W, DY, DX, S) :-
    HW is H * W, HW1 is HW - 1,
    findall(Row, ( between(0, HW1, Q), QY is Q // W, QX is Q mod W,
                   findall(V, ( between(0, HW1, P), PY is P // W, PX is P mod W,
                                ( QY =:= PY + DY, QX =:= PX + DX -> V = 1.0 ; V = 0.0 ) ), Row) ), Rows),
    tensor_from_list(Rows, S).

%% taps(+N, +H, +W, -Taps): the nine taps of a 3x3 convolution over N pictures
%% of H by W as INDEX VECTORS, taps(Is), in the same (dy, dx) order as
%% shifts/3: one number per output pixel, the row of the input pixel it
%% reads, or N*H*W -- the zero row conv2d appends -- outside the picture.
%% As a nonterminal the nine tensors join the rule's temporaries.
taps(N, H, W, taps(Is)) --> { taps(N, H, W, taps(Is)) }, '$te_emit'(Is).
taps(N, H, W, taps(Is)) :-
    Z is N * H * W,
    findall(I, ( member(DY, [-1, 0, 1]), member(DX, [-1, 0, 1]),
                 '$te_tap'(N, H, W, DY, DX, Z, I) ), Is).
'$te_tap'(N, H, W, DY, DX, Z, I) :-
    HW is H * W, N1 is N - 1, H1 is H - 1, W1 is W - 1,
    findall(V, ( between(0, N1, Pn), between(0, H1, Py), between(0, W1, Px),
                 Qy is Py + DY, Qx is Px + DX,
                 ( Qy >= 0, Qy < H, Qx >= 0, Qx < W -> V is float(Pn * HW + Qy * W + Qx) ; V is float(Z) ) ), Vs),
    tensor_from_list(Vs, I).

%% pool_taps(+N, +H, +W, -P): 2x2 average pooling as four index vectors,
%% pool(Is), one per corner of the block, each N*H*W/4 long; up_taps(+N, +H,
%% +W, -U): nearest upsampling back to H by W as one index vector, up(I),
%% N*H*W long. H and W are the BIG picture's, even, as for the matrices.
pool_taps(N, H, W, pool(Is)) --> { pool_taps(N, H, W, pool(Is)) }, '$te_emit'(Is).
pool_taps(N, H, W, pool(Is)) :-
    findall(I, ( member(DY, [0, 1]), member(DX, [0, 1]), '$te_pool_tap'(N, H, W, DY, DX, I) ), Is).
'$te_pool_tap'(N, H, W, DY, DX, I) :-
    HW is H * W, H2 is H // 2, W2 is W // 2, N1 is N - 1, H21 is H2 - 1, W21 is W2 - 1,
    findall(V, ( between(0, N1, Pn), between(0, H21, Cy), between(0, W21, Cx),
                 V is float(Pn * HW + (2 * Cy + DY) * W + 2 * Cx + DX) ), Vs),
    tensor_from_list(Vs, I).
up_taps(N, H, W, up(I)) --> { up_taps(N, H, W, up(I)) }, [I].
up_taps(N, H, W, up(I)) :-
    H2 is H // 2, W2 is W // 2, HW4 is H2 * W2, N1 is N - 1, H1 is H - 1, W1 is W - 1,
    findall(V, ( between(0, N1, Pn), between(0, H1, Y), between(0, W1, X),
                 V is float(Pn * HW4 + (Y // 2) * W2 + X // 2) ), Vs),
    tensor_from_list(Vs, I).

%% pool_matrix(+H, +W, -P): [H*W, H*W/4], each 2x2 block averaged into one
%% pixel of the half-size picture; up_matrix(+H, +W, -U): [H*W/4, H*W], the
%% inverse move, each small pixel copied into its four. H and W are even.
pool_matrix(H, W, P) :-
    HW is H * W, HW1 is HW - 1, W2 is W // 2, HW4 is HW // 4, HW41 is HW4 - 1,
    findall(Row, ( between(0, HW1, Q), QY is Q // W, QX is Q mod W, B is (QY // 2) * W2 + QX // 2,
                   findall(V, ( between(0, HW41, C), ( C =:= B -> V = 0.25 ; V = 0.0 ) ), Row) ), Rows),
    tensor_from_list(Rows, P).
up_matrix(H, W, U) :-
    HW is H * W, HW1 is HW - 1, W2 is W // 2, HW4 is HW // 4, HW41 is HW4 - 1,
    findall(Row, ( between(0, HW41, C), CY is C // W2, CX is C mod W2,
                   findall(V, ( between(0, HW1, Q), QY is Q // W, QX is Q mod W,
                                ( QY // 2 =:= CY, QX // 2 =:= CX -> V = 1.0 ; V = 0.0 ) ), Row) ), Rows),
    tensor_from_list(Rows, U).

%% block_mask(+N, +L, -M): [N*L, N*L] of 0.0 where two positions belong to the
%% same sequence and -1.0e9 elsewhere, added to attention scores before the
%% softmax so a batch of N sequences of L attends within itself.
%% causal_mask(+N, +L, -M): the same, and a position sees only itself and
%% what came before it.
block_mask(N, L, M) :- '$te_mask'(N, L, false, M).
causal_mask(N, L, M) :- '$te_mask'(N, L, true, M).
'$te_mask'(N, L, Causal, M) :-
    NL is N * L, NL1 is NL - 1,
    findall(Row, ( between(0, NL1, I), IS is I // L,
                   findall(V, ( between(0, NL1, J), JS is J // L,
                                ( IS =:= JS, ( Causal == false ; J =< I ) -> V = 0.0 ; V = -1.0e9 ) ), Row) ), Rows),
    tensor_from_list(Rows, M).

%% one_hot(+Ids, +K, -T): a list of N class numbers in [0, K) as an [N, K]
%% tensor of 0.0 and 1.0 -- what cross_entropy/2 wants beside the logits.
one_hot(Ids, K, T) :-
    K1 is K - 1,
    findall(Row, ( member(Id, Ids), findall(V, ( between(0, K1, C), ( C =:= Id -> V = 1.0 ; V = 0.0 ) ), Row) ), Rows),
    tensor_from_list(Rows, T).

%% accuracy(+Logits, +Ids, -Acc): the fraction of rows whose argmax is the id.
accuracy(Logits, Ids, Acc) :-
    tensor_argmax(Logits, 1, A), tensor_to_list(A, Got), tensor_free(A),
    length(Ids, N),
    findall(x, ( nth0(I, Ids, Id), nth0(I, Got, G), round(G) =:= Id ), Hits), length(Hits, H),
    Acc is H / N.

%% ---- the optimisers ---------------------------------------------------------
%% Nothing is mutated: a step answers NEW parameters, and the old ones and
%% the gradients are freed here, so a loop threads the lists.

%% sgd_step(+Ps, +Gs, +LR, -Ps2)
sgd_step([], [], _, []).
sgd_step([P|Ps], [G|Gs], LR, [P2|Ps2]) :-
    P2 := step(P, G, LR), free_all([P, G]),
    sgd_step(Ps, Gs, LR, Ps2).

%% adam_init(+Ps, -State) and adam_step(+Ps, +Gs, +State, +LR, -Ps2, -State2):
%% Adam with beta1 0.9, beta2 0.999, eps 1e-8 and the bias correction folded
%% into the step size. State is adam(T, Ms, Vs, Beta1), the moments as
%% tensors; adam_init(+Ps, +Options, -State) takes [beta1(B)] -- 0.5 is
%% what a GAN wants, so the direction forgets faster than the scale does.
adam_init(Ps, State) :- adam_init(Ps, [], State).
adam_init(Ps, Options, adam(0, Ms, Vs, B1)) :-
    ( member(beta1(B1), Options) -> true ; B1 = 0.9 ),
    findall(M-V, ( member(P, Ps), tensor_shape(P, S), M := zeros(S), V := zeros(S) ), Pairs),
    '$te_unzip'(Pairs, Ms, Vs).
'$te_unzip'([], [], []).
'$te_unzip'([M-V|R], [M|Ms], [V|Vs]) :- '$te_unzip'(R, Ms, Vs).
adam_step(Ps, Gs, adam(T, Ms, Vs, B1), LR, Ps2, adam(T1, Ms2, Vs2, B1)) :-
    T1 is T + 1,
    LRt is LR * sqrt(1.0 - 0.999 ** T1) / (1.0 - B1 ** T1),
    '$te_adam'(Ps, Gs, Ms, Vs, LRt, B1, Ps2, Ms2, Vs2).
'$te_adam'([], [], [], [], _, _, [], [], []).
'$te_adam'([P|Ps], [G|Gs], [M|Ms], [V|Vs], LRt, B1, [P2|Ps2], [M2|Ms2], [V2|Vs2]) :-
    OneMinus is 1.0 - B1,
    M2 := M * B1 + G * OneMinus,
    V2 := V * 0.999 + (G ^ 2.0) * 0.001,
    D := M2 / (sqrt(V2) + 1.0e-8),
    P2 := step(P, D, LRt),
    free_all([P, G, M, V, D]),
    '$te_adam'(Ps, Gs, Ms, Vs, LRt, B1, Ps2, Ms2, Vs2).

%% ---- the store ------------------------------------------------------------------
%% params_save(+Name, +Ps) asserts every tensor in Ps as its shape and its
%% values, in chunks of 120 numbers, under Name; params_load(+Name, -Ps)
%% reads them back as PARAMETERS, in order. The facts live in the knowledge
%% base like any other, so a model trained by one process is loaded by the
%% next -- what model_save/model_load do for a model_new model.
:- dynamic '$te_param'/3.
:- dynamic '$te_chunk'/4.
params_save(Name, Ps) :-
    '$te_forget'(Name),
    '$te_save'(Ps, Name, 0).
'$te_forget'(Name) :-
    ( retract('$te_param'(Name, _, _)) -> '$te_forget'(Name) ; true ),
    ( retract('$te_chunk'(Name, _, _, _)) -> '$te_forget'(Name) ; true ).
'$te_save'([], _, _).
'$te_save'([P|Ps], Name, I) :-
    tensor_shape(P, Shape), tensor_to_list(P, L), flatten(L, Flat),
    assertz('$te_param'(Name, I, Shape)),
    '$te_chunks'(Flat, Name, I, 0),
    I1 is I + 1,
    '$te_save'(Ps, Name, I1).
'$te_chunks'([], _, _, _) :- !.
'$te_chunks'(Flat, Name, I, Seq) :-
    '$te_take'(Flat, 120, Chunk, Rest),
    assertz('$te_chunk'(Name, I, Seq, Chunk)),
    Seq1 is Seq + 1,
    '$te_chunks'(Rest, Name, I, Seq1).
'$te_take'(Xs, 0, [], Xs) :- !.
'$te_take'([], _, [], []) :- !.
'$te_take'([X|Xs], N, [X|Cs], Rest) :- N1 is N - 1, '$te_take'(Xs, N1, Cs, Rest).
params_load(Name, Ps) :-
    findall(I-Shape, '$te_param'(Name, I, Shape), Pairs0), msort(Pairs0, Pairs),
    ( Pairs == [] -> throw(error(existence_error(params, Name), params_load/2)) ; true ),
    findall(P, ( member(I-Shape, Pairs),
                 findall(Seq-Chunk, '$te_chunk'(Name, I, Seq, Chunk), Cs0), msort(Cs0, Cs),
                 findall(X, ( member(_-Chunk, Cs), member(X, Chunk) ), Flat),
                 tensor_from_list(Flat, T0), P := parameter(reshape(T0, Shape)), tensor_free(T0) ), Ps).
