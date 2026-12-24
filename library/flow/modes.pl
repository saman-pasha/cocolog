%% library(flow/chart), part: the hand-kept table of tests and of every
%% builtin's modes and determinism.

%% open/3 and read_term/3 below, in the table of calls the engine refuses,
%% are library(stream)'s
:- use_module(library(stream)).

flow_test('<', 2).
flow_test('>', 2).
flow_test('=<', 2).
flow_test('>=', 2).
flow_test('=:=', 2).
flow_test('=\\=', 2).
flow_test('==', 2).
flow_test('\\==', 2).
flow_test('@<', 2).
flow_test('@>', 2).
flow_test('@=<', 2).
flow_test('@>=', 2).
flow_test('\\=', 2).
flow_test('=@=', 2).
flow_test('\\=@=', 2).
flow_test(subsumes_term, 2).
%% swipl's (3.68.0)
flow_test('?=', 2).
flow_test(same_term, 2).
flow_test(var, 1).
flow_test(nonvar, 1).
flow_test(atom, 1).
flow_test(number, 1).
flow_test(rational, 1).
flow_test(integer, 1).
flow_test(float, 1).
flow_test(atomic, 1).
flow_test(compound, 1).
flow_test(callable, 1).
flow_test(is_list, 1).
flow_test(ground, 1).
flow_test(attvar, 1).
flow_test(is_dict, 1).
flow_test(is_dict, 2).
flow_test(acyclic_term, 1).
flow_test(cyclic_term, 1).
flow_test(string, 1).

%% THE HAND-KEPT TABLE: a builtin's or a library predicate's argument modes
%% and determinism, a line per way of calling it, as SWI's manual lists
%% them. det never fails; semidet may fail and leaves no choice; nondet may
%% leave one. A call takes the first line its modes meet (flow_mode_for/5)
%% and else the first line, CHECKING what that line would produce: a det
%% builtin handed its output already bound only compares, and can fail. F1
%% makes the table complete against the engine's own builtin table; the
%% prototype carries what charts usually meet.
flow_mode(is, 2, ['-', '+'], det).
flow_mode(succ, 2, ['?', '?'], semidet).
flow_mode(plus, 3, ['?', '?', '?'], semidet).
%% swipl's, in arithmetic (3.69.0)
flow_mode(divmod, 4, ['+', '+', '-', '-'], det).
flow_mode(nth_integer_root_and_remainder, 4, ['+', '+', '-', '-'], det).
flow_mode(float_class, 2, ['+', '-'], det).
flow_mode(float_parts, 4, ['+', '-', '-', '-'], det).
flow_mode(bounded_number, 3, ['?', '?', '+'], semidet).
flow_mode(functor, 3, ['+', '-', '-'], det).
flow_mode(functor, 3, ['-', '+', '+'], det).
flow_mode(arg, 3, ['+', '+', '?'], semidet).
flow_mode(arg, 3, ['-', '+', '?'], nondet).
flow_mode(setarg, 3, ['+', '+', '?'], semidet).
flow_mode(nb_setarg, 3, ['+', '+', '?'], semidet).
%% dicts (5.0.0); '.'/3 is what `Dict.Function' calls
flow_mode(dict_pairs, 3, ['+', '-', '-'], det).
flow_mode(dict_pairs, 3, ['-', '?', '+'], det).
flow_mode(dict_create, 3, ['-', '?', '+'], det).
flow_mode(get_dict, 3, ['+', '+', '-'], semidet).
flow_mode(get_dict, 3, ['-', '+', '-'], nondet).
flow_mode(get_dict, 5, ['+', '+', '-', '-', '+'], semidet).
flow_mode(put_dict, 3, ['+', '+', '-'], det).
flow_mode(put_dict, 4, ['+', '+', '?', '-'], det).
flow_mode(del_dict, 4, ['+', '+', '?', '-'], semidet).
flow_mode(select_dict, 3, ['+', '+', '-'], semidet).
flow_mode(':<', 2, ['+', '+'], semidet).
flow_mode('>:<', 2, ['+', '+'], semidet).
flow_mode(b_set_dict, 3, ['+', '+', '?'], det).
flow_mode(nb_set_dict, 3, ['+', '+', '?'], det).
flow_mode(nb_link_dict, 3, ['+', '+', '?'], det).
flow_mode('.', 3, ['+', '+', '-'], nondet).
%% continuations (5.1.0): what a goal leaves when it shifts, and it called again
flow_mode(reset, 3, ['+', '?', '-'], nondet).
flow_mode(shift, 1, ['+'], semidet).
flow_mode(shift_for_copy, 1, ['+'], semidet).
flow_mode(call_continuation, 1, ['+'], nondet).
flow_mode('=..', 2, ['+', '-'], det).
flow_mode('=..', 2, ['-', '+'], det).
flow_mode(copy_term, 2, ['+', '-'], det).
flow_mode(term_variables, 2, ['+', '-'], det).
%% attributed variables (5.2.0); attvar/1 is a test, above
flow_mode(copy_term_nat, 2, ['+', '-'], det).
flow_mode(term_attvars, 2, ['+', '-'], det).
flow_mode(put_attr, 3, ['-', '+', '?'], det).
flow_mode(get_attr, 3, ['?', '+', '?'], semidet).
flow_mode(del_attr, 2, ['?', '+'], det).
flow_mode(get_attrs, 2, ['?', '?'], semidet).
flow_mode(put_attrs, 2, ['-', '+'], det).
flow_mode(del_attrs, 1, ['?'], det).
flow_mode(nonground, 2, ['+', '?'], semidet).
%% swipl's (3.68.0): the list's tail given, and the variables met once
flow_mode(term_variables, 3, ['+', '-', '?'], det).
flow_mode(term_singletons, 2, ['+', '-'], det).
%% swipl's numbervars/4 and the clause numbervars/3 is over it (3.40.0): an
%% end already given only compares
flow_mode(numbervars, 3, ['?', '+', '-'], det).
flow_mode(numbervars, 4, ['?', '+', '-', '+'], det).
flow_mode(atom_codes, 2, ['+', '-'], det).
flow_mode(atom_codes, 2, ['-', '+'], det).
flow_mode(atom_chars, 2, ['+', '-'], det).
flow_mode(atom_chars, 2, ['-', '+'], det).
flow_mode(char_code, 2, ['+', '-'], det).
flow_mode(char_code, 2, ['-', '+'], det).
flow_mode(atom_length, 2, ['+', '-'], det).
flow_mode(atom_number, 2, ['+', '-'], semidet).
flow_mode(atom_number, 2, ['-', '+'], det).
flow_mode(number_codes, 2, ['+', '-'], det).
flow_mode(number_codes, 2, ['-', '+'], det).
flow_mode(name, 2, ['+', '?'], semidet).
flow_mode(name, 2, ['-', '+'], det).
flow_mode(atom_concat, 3, ['+', '+', '-'], det).
flow_mode(atom_concat, 3, ['-', '-', '+'], nondet).
flow_mode(atom_concat, 3, ['?', '?', '?'], semidet).
flow_mode(sub_atom, 5, ['+', '?', '?', '?', '?'], nondet).
flow_mode(atomic_list_concat, 2, ['+', '-'], det).
flow_mode(atomic_list_concat, 3, ['+', '+', '-'], det).
flow_mode(atomic_list_concat, 3, ['-', '+', '+'], det).
flow_mode(upcase_atom, 2, ['+', '-'], det).
flow_mode(term_to_atom, 2, ['+', '-'], det).
flow_mode(term_to_atom, 2, ['-', '+'], det).
flow_mode(format, 1, ['+'], det).
flow_mode(format, 2, ['+', '+'], det).
flow_mode(format, 3, ['+', '+', '+'], det).
flow_mode(write, 1, ['+'], det).
flow_mode(print, 1, ['+'], det).
flow_mode(writeln, 1, ['+'], det).
flow_mode(write_canonical, 1, ['+'], det).
flow_mode(nl, 0, [], det).
flow_mode(tab, 1, ['+'], det).
flow_mode(read_term, 3, ['+', '-', '+'], det).
flow_mode(read, 1, ['-'], det).
flow_mode(assertz, 1, ['+'], det).
flow_mode(asserta, 1, ['+'], det).
flow_mode(assert, 1, ['+'], det).
%% re-executable, each answer a clause that stood when the walk began (3.28.0)
flow_mode(retract, 1, ['?'], nondet).
flow_mode(retractall, 1, ['?'], det).
flow_mode(clause, 2, ['+', '?'], nondet).
flow_mode(nb_setval, 2, ['+', '+'], det).
flow_mode(nb_getval, 2, ['+', '-'], det).
flow_mode(b_setval, 2, ['+', '+'], det).
flow_mode(b_getval, 2, ['+', '-'], det).
flow_mode(nb_current, 2, ['+', '?'], semidet).
flow_mode(nb_current, 2, ['-', '?'], nondet).
flow_mode(nb_delete, 1, ['+'], det).
flow_mode(length, 2, ['+', '-'], det).
flow_mode(length, 2, ['-', '+'], det).
flow_mode(length, 2, ['+', '+'], semidet).
flow_mode(length, 2, ['?', '?'], nondet).
flow_mode(between, 3, ['+', '+', '?'], nondet).
flow_mode(msort, 2, ['+', '-'], det).
flow_mode(sort, 2, ['+', '-'], det).
flow_mode(sort, 4, ['+', '+', '+', '-'], det).
flow_mode(keysort, 2, ['+', '-'], det).
flow_mode(member, 2, ['?', '+'], nondet).
flow_mode(memberchk, 2, ['?', '+'], semidet).
flow_mode(append, 3, ['?', '?', '?'], nondet).
flow_mode(append, 2, ['+', '-'], det).
flow_mode(reverse, 2, ['+', '-'], det).
flow_mode(nth0, 3, ['?', '+', '?'], nondet).
flow_mode(nth1, 3, ['?', '+', '?'], nondet).
flow_mode(last, 2, ['+', '-'], semidet).
flow_mode(last, 2, ['?', '?'], nondet).
flow_mode(sum_list, 2, ['+', '-'], det).
flow_mode(sumlist, 2, ['+', '-'], det).
flow_mode(max_list, 2, ['+', '-'], semidet).
flow_mode(min_list, 2, ['+', '-'], semidet).
flow_mode(numlist, 3, ['+', '+', '-'], det).
flow_mode(list_to_set, 2, ['+', '-'], det).
flow_mode(delete, 3, ['+', '+', '-'], det).
flow_mode(subtract, 3, ['+', '+', '-'], det).
flow_mode(select, 3, ['?', '?', '?'], nondet).
flow_mode(exclude, 3, [':', '+', '-'], det).
flow_mode(include, 3, [':', '+', '-'], det).
flow_mode(maplist, 2, [':', '?'], semidet).
flow_mode(maplist, 3, [':', '?', '?'], semidet).
flow_mode(maplist, 4, [':', '?', '?', '?'], semidet).
flow_mode(foldl, 4, [':', '+', '+', '-'], semidet).
flow_mode(flatten, 2, ['+', '-'], det).
flow_mode(halt, 0, [], det).
flow_mode(halt, 1, ['+'], det).
%% library(error)'s raisers that are C (4.10.0): they raise, as halt/0 ends the
%% process, and what follows one is drawn as after any goal that cannot fail
flow_mode(existence_error, 3, ['+', '+', '+'], det).
flow_mode(permission_error, 3, ['+', '+', '+'], det).
flow_mode(representation_error, 1, ['+'], det).
flow_mode(resource_error, 1, ['+'], det).
flow_mode(syntax_error, 1, ['+'], det).
flow_mode(get_time, 1, ['-'], det).
%% swipl's (4.10.0)
flow_mode(create_prolog_flag, 3, ['+', '+', '+'], det).
flow_mode(sleep, 1, ['+'], det).
flow_mode(statistics, 2, ['+', '-'], det).
flow_mode(garbage_collect, 0, [], det).
flow_mode(list_to_assoc, 2, ['+', '-'], det).
flow_mode(put_assoc, 4, ['+', '+', '+', '-'], det).
flow_mode(get_assoc, 3, ['+', '+', '?'], semidet).
flow_mode(pairs_keys_values, 3, ['+', '-', '-'], det).
flow_mode(pairs_keys_values, 3, ['-', '+', '+'], det).
flow_mode(read_file_to_codes, 2, ['+', '-'], det).
flow_mode(open, 3, ['+', '+', '-'], det).
flow_mode(open, 4, ['+', '+', '-', '+'], det).
flow_mode(close, 1, ['+'], det).
flow_mode(codes_lines, 2, ['+', '-'], det).
flow_mode(codes_lines, 2, ['-', '+'], det).

%% ---- the rest of the engine's C builtins, so every one has a line ------
%% (test/flowchart.pl holds the table to the generated list of them).
%% findall/3,4, forall/2, aggregate_all/3 and =/2 are walked by the
%% analysis itself; their lines are here for completeness.
flow_mode((=), 2, ['?', '?'], semidet).
flow_mode(findall, 3, ['?', ':', '-'], det).
flow_mode(findall, 4, ['?', ':', '-', '?'], det).
flow_mode(forall, 2, [':', ':'], semidet).
flow_mode(aggregate_all, 3, ['+', ':', '-'], semidet).
flow_mode(compare, 3, ['-', '+', '+'], det).
flow_mode(compare, 3, ['+', '+', '+'], semidet).
flow_mode(unify_with_occurs_check, 2, ['?', '?'], semidet).
flow_mode(unifiable, 3, ['?', '?', '-'], semidet).
flow_mode(call_limited, 3, [':', '+', '-'], semidet).
flow_mode(call_metered, 4, [':', '+', '-', '-'], det).
flow_mode(with_output_to, 2, ['+', ':'], semidet).
%% library(builtins)' clauses over the engine's cleanup frame (3.1.0): the
%% goal's own answers, as many as it has
flow_mode(setup_call_cleanup, 3, [':', ':', ':'], nondet).
flow_mode(setup_call_catcher_cleanup, 4, [':', ':', '?', ':'], nondet).
flow_mode(call_cleanup, 2, [':', ':'], nondet).
%% swipl's ISO repeat/0 (3.39.0): an answer at every retry, its choice
%% point kept for ever
flow_mode(repeat, 0, [], nondet).
flow_mode(char_type, 2, ['+', '+'], semidet).
flow_mode(char_type, 2, ['?', '?'], nondet).
flow_mode(code_type, 2, ['+', '+'], semidet).
flow_mode(code_type, 2, ['?', '?'], nondet).
flow_mode(downcase_atom, 2, ['+', '-'], det).
flow_mode(number_chars, 2, ['+', '-'], det).
flow_mode(number_chars, 2, ['-', '+'], det).
flow_mode(atom_string, 2, ['+', '-'], det).
flow_mode(atom_string, 2, ['-', '+'], det).
flow_mode(number_string, 2, ['-', '+'], det).
flow_mode(string_chars, 2, ['+', '-'], det).
flow_mode(string_chars, 2, ['-', '+'], det).
flow_mode(string_codes, 2, ['+', '-'], det).
flow_mode(string_codes, 2, ['-', '+'], det).
flow_mode(string_bytes, 3, ['+', '-', '+'], det).
flow_mode(string_bytes, 3, ['-', '+', '+'], det).
flow_mode(string_to_atom, 2, ['+', '-'], det).
flow_mode(string_to_atom, 2, ['-', '+'], det).
flow_mode(string_concat, 3, ['+', '+', '-'], det).
flow_mode(string_concat, 3, ['-', '-', '+'], nondet).
flow_mode(string_length, 2, ['+', '-'], det).
flow_mode(string_lower, 2, ['+', '-'], det).
flow_mode(string_upper, 2, ['+', '-'], det).
flow_mode(split_string, 4, ['+', '+', '+', '-'], det).
flow_mode(term_string, 2, ['+', '-'], det).
flow_mode(term_string, 2, ['-', '+'], det).
%% ---- the text predicates added with the rationals (2.5.0) ---------------
flow_mode(term_string, 3, ['+', '-', '+'], det).
flow_mode(term_string, 3, ['-', '+', '+'], det).
flow_mode(atom_to_term, 3, ['+', '-', '-'], det).
flow_mode(read_term_from_atom, 3, ['+', '-', '+'], det).
flow_mode(text_to_string, 2, ['+', '-'], det).
flow_mode(text_to_string, 2, ['+', '+'], semidet).
flow_mode(atomics_to_string, 2, ['+', '-'], det).
flow_mode(atomics_to_string, 2, ['+', '+'], semidet).
flow_mode(atomics_to_string, 3, ['+', '+', '-'], det).
flow_mode(atomics_to_string, 3, ['+', '+', '+'], semidet).
%% an unbound tail splits the string at the separator (3.50.0), the parts
%% atoms, as atomic_list_concat/3's
flow_mode(atomics_to_string, 3, ['-', '+', '+'], det).
flow_mode(atomic_concat, 3, ['+', '+', '-'], det).
flow_mode(atomic_concat, 3, ['+', '+', '+'], semidet).
flow_mode(get_string_code, 3, ['+', '+', '-'], det).
flow_mode(get_string_code, 3, ['+', '+', '+'], semidet).
flow_mode(sub_atom_icasechk, 3, ['+', '?', '+'], semidet).
flow_mode(rational, 3, ['?', '-', '-'], det).
flow_mode(set_random, 1, ['+'], det).
flow_mode(random_property, 1, ['?'], semidet).
flow_mode(text_concat, 3, ['+', '+', '-'], det).
flow_mode(text_concat, 3, ['?', '?', '?'], nondet).
flow_mode(write_term, 2, ['+', '+'], det).
flow_mode(writeq, 1, ['+'], det).
flow_mode(flush_output, 0, [], det).
flow_mode(listing, 0, [], det).
flow_mode(listing, 1, ['?'], det).
flow_mode(portray_clause, 1, ['+'], det).
flow_mode(op, 3, ['+', '+', '+'], det).
flow_mode(current_prolog_flag, 2, ['+', '-'], semidet).
flow_mode(current_prolog_flag, 2, ['?', '?'], nondet).
flow_mode(set_prolog_flag, 2, ['+', '+'], det).
flow_mode(abolish, 1, ['+'], det).
flow_mode(abolish, 2, ['+', '+'], det).
flow_mode((dynamic), 1, ['+'], det).
flow_mode((discontiguous), 1, ['+'], det).
flow_mode((multifile), 1, ['+'], det).
%% a program file's clause then takes the name over, an ISO one's too (3.1.0)
flow_mode(redefine_system_predicate, 1, ['+'], det).
%% public/1, volatile/1, module_transparent/1 and thread_local/1's C half,
%% the kind first (3.2.0)
flow_mode('$declare', 2, ['+', '+'], det).
%% what a part of a directive's declaration raised, reported where the
%% directive stands (3.1.0): always true
flow_mode('$decl_report', 2, ['+', '+'], det).
%% the predicates an unknown procedure's name is near, for print_message/2's
%% message of it (3.3.0): fails for a name that is neither an atom nor
%% a compound
flow_mode('$dwim_predicates', 2, ['+', '-'], semidet).
%% aggregate.pl's foreach/2: the arguments of a template unbound again
%% (3.19.0, swipl's)
flow_mode('$unbind_template', 1, ['+'], det).
%% ordsets.pl's: the cells of a list skipped, and what stands after them
%% (3.19.0, swipl's)
flow_mode('$skip_list', 3, ['-', '?', '-'], det).
%% style_check/1's word (3.67.0, swipl's): the old one, and the new where
%% it is an integer -- fails else
flow_mode('$style_check', 2, ['?', '+'], semidet).
flow_mode(ensure_loaded, 1, ['+'], det).
flow_mode(use_module, 1, ['+'], det).
flow_mode(use_module, 2, ['+', '+'], det).
flow_mode(consult, 1, ['+'], det).
flow_mode(load_files, 2, ['+', '+'], det).
flow_mode('$lf_file', 2, ['+', '+'], det).
%% autoload/1,2's file, left for the first call that nothing defines (5.4.0)
flow_mode(autoload, 1, ['+'], det).
flow_mode(autoload, 2, ['+', '+'], det).
flow_mode('$lf_say', 1, ['+'], det).
flow_mode('$lf_source', 2, ['+', '-'], semidet).
flow_mode(prewarm, 1, ['+'], det).
flow_mode(trace, 0, [], det).
flow_mode(notrace, 0, [], det).
flow_mode(getenv, 2, ['+', '-'], semidet).
flow_mode(setenv, 2, ['+', '+'], det).
flow_mode(unsetenv, 1, ['+'], det).
%% swipl's flags (3.70.0): a key's value, the key made worth 0 where it is
%% new; a value set; flag/3's update, which fails where Old does not
%% unify; whether a key was made; and every key made
flow_mode(get_flag, 2, ['+', '?'], semidet).
flow_mode(set_flag, 2, ['+', '+'], det).
flow_mode('$flag_update', 3, ['+', '?', '+'], semidet).
flow_mode('$flag_known', 1, ['+'], semidet).
flow_mode('$flag_keys', 1, ['-'], det).
%% shell/2 (3.70.0): the command's exit status
flow_mode(shell, 2, ['+', '-'], det).
%% collation_key/2 (3.76.0): an atom's key, the string its text is; a key
%% given is compared as a term
flow_mode(collation_key, 2, ['+', '-'], det).
flow_mode(collation_key, 2, ['+', '+'], semidet).
%% the clock (3.77.0): a stamp's date, a date's stamp (a float, so a stamp
%% given is a test), and a time written as a format says, to a sink
flow_mode(stamp_date_time, 3, ['+', '-', '+'], det).
flow_mode(stamp_date_time, 3, ['+', '+', '+'], semidet).
flow_mode(date_time_stamp, 2, ['+', '-'], det).
flow_mode(date_time_stamp, 2, ['+', '+'], semidet).
flow_mode(format_time, 3, ['+', '+', '+'], det).
flow_mode(format_time, 4, ['+', '+', '+', '+'], det).
%% the halt's hooks (3.71.0): one added, the hooks as they stand, one that
%% has run taken away
flow_mode('$at_halt_add', 3, ['+', '+', '+'], det).
flow_mode('$at_halt_list', 1, ['-'], det).
flow_mode('$at_halt_erase', 1, ['+'], det).
%% findnsols/4,5's bags (3.72.0): one made, an answer put in it with the
%% count of its answers so far, its chunk made a list, and the bag given
%% back
flow_mode('$record_id', 1, ['-'], det).
flow_mode('$term_kept', 2, [?, ?], det).
flow_mode('$bag_new', 1, ['-'], det).
flow_mode('$bag_add', 3, ['+', '+', '-'], det).
flow_mode('$bag_collect', 3, ['+', '?', '?'], semidet).
flow_mode('$bag_free', 1, ['+'], det).
%% call_with_inference_limit/3's halves (3.73.0): the limit set and the
%% one before it given; a ball taken where it is the limit's, any other
%% thrown again; the limit put back and fail; the limit put back and
%% whether the goal left a choice point; the limit set again on a redo
flow_mode('$inference_limit', 2, ['+', '-'], det).
flow_mode('$inference_limit_except', 3, ['+', '+', '-'], semidet).
flow_test('$inference_limit_false', 1).
flow_mode('$inference_limit_exit', 2, ['+', '-'], det).
flow_mode('$inference_limit_redo', 2, ['+', '+'], det).
%% call_with_depth_limit/3's halves (3.74.0): the limit set, the one
%% before it and the depth reached given; a ball the limit's own call
%% passes on with the limit put back; the limit put back and the goal's
%% failure told from the limit's; the limit put back, the depth the goal
%% reached and whether it left a choice point; the limit set again on a
%% redo
flow_mode('$depth_limit', 3, ['+', '-', '-'], det).
flow_mode('$depth_limit_except', 3, ['+', '+', '+'], det).
flow_mode('$depth_limit_false', 3, ['+', '+', '-'], semidet).
flow_mode('$depth_limit_exit', 4, ['+', '+', '-', '-'], det).
flow_mode('$depth_limit_redo', 2, ['+', '+'], det).
%% source_file/1,2's and current_module/1's halves (3.78.0): the source
%% files in their order; whether a file is one; a file's predicates, the
%% last registered first; a predicate's file, its first; a multifile
%% predicate's files, which fails for any other; and the modules
flow_mode('$source_files', 1, ['-'], det).
flow_mode('$source_file_loaded', 1, ['+'], semidet).
flow_mode('$source_file_predicates', 2, ['+', '-'], semidet).
flow_mode('$source_file', 2, ['+', '?'], semidet).
flow_mode('$source_file_multi', 2, ['+', '-'], semidet).
flow_mode('$modules', 1, ['-'], det).
flow_mode(source_location, 2, ['-', '-'], semidet).
%% prolog_load_context/2's C half (3.14.0): the load's file, its source and
%% the term's place while a hook or a directive of it runs, failing
%% anywhere else; and since 3.51.0 the module, `user' where no load reads,
%% the term's bindings, `[]' there, the term, `[]' in a directive and
%% failing outside a load, and whether the load reads a file again
flow_mode('$load_context', 2, ['+', '-'], semidet).
%% predicate_property/2's implementation_module(M) of a head named (3.41.0,
%% swipl's property_predicate/2): fails for a head that is no callable term
flow_mode('$pred_impl', 2, ['+', '-'], semidet).
%% predicate_property/2's autoload of a head named (3.42.0, swipl's
%% define_or_generate/1): a library module's export the program's from
%% then on, for current_predicate/1; always true
flow_mode('$pp_autoload', 1, ['+'], det).
%% the goal a setup or a cleanup calls, as swipl's C calls it (3.44.0):
%% fails for a kind that is no integer
flow_mode('$c_goal', 3, ['+', '+', '-'], semidet).
flow_mode(print_message, 2, ['+', '+'], det).
flow_mode(print_message_lines, 3, ['+', '+', '+'], det).
flow_mode(message_to_string, 2, ['+', '-'], det).
flow_mode(working_directory, 2, ['-', '?'], det).
flow_mode(absolute_file_name, 2, ['+', '-'], det).
flow_mode(is_absolute_file_name, 1, ['+'], semidet).
flow_mode(expand_file_name, 2, ['+', '-'], det).
flow_mode(exists_file, 1, ['+'], semidet).
flow_mode(exists_directory, 1, ['+'], semidet).
flow_mode(access_file, 2, ['+', '+'], semidet).
flow_mode(same_file, 2, ['+', '+'], semidet).
flow_mode(size_file, 2, ['+', '-'], det).
flow_mode(time_file, 2, ['+', '-'], det).
flow_mode(read_link, 3, ['+', '-', '-'], semidet).
flow_mode(directory_files, 2, ['+', '-'], det).
flow_mode(make_directory, 1, ['+'], semidet).      % fails on a name already taken
flow_mode(delete_directory, 1, ['+'], det).
flow_mode(delete_file, 1, ['+'], det).
flow_mode(rename_file, 2, ['+', '+'], det).
flow_mode(tmp_file, 2, ['+', '-'], det).
flow_mode(write_file_from_codes, 2, ['+', '+'], det).
flow_mode(append_file_from_codes, 2, ['+', '+'], det).
flow_mode(vacuum_kb, 0, [], det).
flow_mode(vacuum_kb, 1, ['+'], det).
flow_mode(zigurat_begin, 0, [], det).
flow_mode(zigurat_commit, 0, [], det).
flow_mode(zigurat_hold, 1, ['+'], det).
flow_mode(zigurat_rollback, 0, [], det).
flow_mode(zigurat_auto_commit, 1, ['+'], det).
flow_mode(zigurat_isolation, 1, ['+'], det).
flow_mode(zigurat_transaction_id, 1, ['-'], det).
flow_mode(zigurat_compile, 1, ['+'], det).
flow_mode(zigurat_call, 2, ['+', '?'], semidet).
flow_mode(zigurat_call, 3, ['+', '+', '?'], semidet).
flow_mode(zigurat_kb, 1, ['-'], det).
flow_mode(zigurat_incarnation, 1, ['-'], det).
flow_mode(zigurat_alive, 2, ['+', '-'], det).

%% WHAT A CALL'S SUCCESS SAYS BEYOND ITS LINE (1.11.4, from cicili-lang's
%% report). A SINK holds the text written once the call is past: format/3's
%% and with_output_to/2's atom(A), string(S), codes(Cs) and chars(Cs) are
%% bound, and codes(Cs, T) and chars(Cs, T) are lists open at T. The line's
%% `+' says none of it: `format(atom(A), '~w', [F]), sub_atom(A, 0, 1, _,
%% '-')' took A for free, and sub_atom/5 for an instantiation error.
flow_sink_arg(format, 3, 1).
flow_sink_arg(with_output_to, 2, 1).

flow_sink_binds(atom(X), X, []).
flow_sink_binds(string(X), X, []).
flow_sink_binds(codes(X), X, []).
flow_sink_binds(chars(X), X, []).
flow_sink_binds(codes(X, _), [], X).
flow_sink_binds(chars(X, _), [], X).

%% TEXT MADE FROM TEXT BINDS EVERY ARGUMENT, whichever way it ran: past
%% atomic_list_concat([op, W|_], '.', Name) W is bound -- Name split, or the
%% list joined, which needs it ground -- though a list partly bound meets
%% the joining line, (+, +, -), whose `+' binds nothing (cicili-lang's
%% cpp_dbg_op_spell/2: `W is free on every path to here', reached with Name
%% partly bound). In cocolog each of these raises or leaves no variable in
%% any argument -- atom_length/2, string_length/2, atom_string/2 and
%% split_string/4 among them since they read their text as swipl's
%% PL_get_text does and refuse a compound (2.16.1 and 3.0.0); through
%% 2.16.0 they wrote any term and left its variables as they were.
%% term_to_atom/2 reads a term, and the term may hold variables.
flow_binds_all(atomic_list_concat, 2).
flow_binds_all(atomic_list_concat, 3).
flow_binds_all(atomics_to_string, 2).
flow_binds_all(atomics_to_string, 3).
flow_binds_all(atom_codes, 2).
flow_binds_all(atom_chars, 2).
flow_binds_all(char_code, 2).
flow_binds_all(atom_concat, 3).
flow_binds_all(sub_atom, 5).
flow_binds_all(number_codes, 2).
flow_binds_all(atom_number, 2).
flow_binds_all(string_concat, 3).
flow_binds_all(sub_string, 5).
flow_binds_all(string_chars, 2).
flow_binds_all(string_codes, 2).
flow_binds_all(string_bytes, 3).
flow_binds_all(number_string, 2).
flow_binds_all(atom_length, 2).
flow_binds_all(string_length, 2).
flow_binds_all(atom_string, 2).
flow_binds_all(split_string, 4).
%% and a number taken apart into numbers (3.69.0): each raises where an
%% input is unbound, and makes every output
flow_binds_all(divmod, 4).
flow_binds_all(nth_integer_root_and_remainder, 4).
flow_binds_all(float_class, 2).
flow_binds_all(float_parts, 4).
flow_binds_all(bounded_number, 3).

%% the line a call takes: the first whose modes it meets (a bound argument
%% meets + or ?, a free one - or ?), else the first line, which then only
%% checks where it would have produced -- det becomes semidet
flow_mode_for(N, A, Ms, DMs, Det) :-
    (   flow_mode(N, A, DMs, Det), flow_modes_meet(Ms, DMs) -> true
    ;   flow_mode(N, A, DMs, Det0), flow_modes_meet_loosely(Ms, DMs)
    ->  (   Det0 == det, flow_partial_output(Ms, DMs) -> Det = semidet ; Det = Det0 )
    ;   flow_mode(N, A, DMs, Det0), !,
        (   Det0 == det -> Det = semidet ; Det = Det0 )
    ).

%% a partly bound argument may be what either side of a line needs: G =..
%% [C, W] with W free is the (-, +) line, its list a proper one. Where it
%% stands for an output the answer is unified with it, which can fail:
%% A =.. [K, which(W, C)] tests what A is
flow_modes_meet_loosely([], []).
flow_modes_meet_loosely([M|Ms], [D|Ds]) :-
    (   flow_mode_meets(M, D) -> true ; M == '?' ), !,
    flow_modes_meet_loosely(Ms, Ds).

flow_modes_meet([], []).
flow_modes_meet([M|Ms], [D|Ds]) :-
    flow_mode_meets(M, D), !,
    flow_modes_meet(Ms, Ds).

flow_mode_meets(_, '?').
flow_mode_meets(_, ':').
flow_mode_meets('+', '+').
flow_mode_meets('-', '-').


%% CALLS THE ENGINE REFUSES. Each row says that Name/Arity raises an error
%% when it runs with every argument at Positions unbound --
%% instantiation_error, or type_error where cocolog says so -- whatever
%% the others hold, and Example is such a call: test/flowchart.pl calls
%% every Example and requires the error. A call of one of these whose
%% arguments there are free on every path to it is an instantiation
%% finding. The mode table's `+' above says INPUT, which is not the same
%% thing: write(X) and format(F, X) take an unbound X and print it.
flow_raises_unbound(atom_length, 2, [1], atom_length(_, 3)).
flow_raises_unbound(atom_codes, 2, [1, 2], atom_codes(_, _)).
flow_raises_unbound(atom_chars, 2, [1, 2], atom_chars(_, _)).
flow_raises_unbound(char_code, 2, [1, 2], char_code(_, _)).
flow_raises_unbound(number_codes, 2, [1, 2], number_codes(_, _)).
flow_raises_unbound(atom_number, 2, [1, 2], atom_number(_, _)).
flow_raises_unbound(atom_string, 2, [1, 2], atom_string(_, _)).
flow_raises_unbound(number_string, 2, [1, 2], number_string(_, _)).
flow_raises_unbound(string_codes, 2, [1, 2], string_codes(_, _)).
flow_raises_unbound(string_chars, 2, [1, 2], string_chars(_, _)).
flow_raises_unbound(string_bytes, 3, [1, 2], string_bytes(_, _, utf8)).
flow_raises_unbound(string_to_atom, 2, [1, 2], string_to_atom(_, _)).
flow_raises_unbound(upcase_atom, 2, [1], upcase_atom(_, 'X')).
flow_raises_unbound(succ, 2, [1, 2], succ(_, _)).
flow_raises_unbound(plus, 3, [1, 2], plus(_, _, 3)).
flow_raises_unbound(plus, 3, [2, 3], plus(1, _, _)).
flow_raises_unbound(plus, 3, [1, 3], plus(_, 1, _)).
flow_raises_unbound(atom_concat, 3, [1, 3], atom_concat(_, a, _)).
flow_raises_unbound(atom_concat, 3, [2, 3], atom_concat(a, _, _)).
flow_raises_unbound(string_concat, 3, [1, 3], string_concat(_, a, _)).
flow_raises_unbound(string_concat, 3, [2, 3], string_concat(a, _, _)).
flow_raises_unbound(sub_atom, 5, [1], sub_atom(_, 0, 1, _, _)).
flow_raises_unbound(sub_string, 5, [1], sub_string(_, 0, 1, _, _)).
flow_raises_unbound(sub_atom_icasechk, 3, [1], sub_atom_icasechk(_, _, a)).
flow_raises_unbound(sub_atom_icasechk, 3, [3], sub_atom_icasechk(abc, _, _)).
flow_raises_unbound(name, 2, [1, 2], name(_, _)).
flow_raises_unbound(split_string, 4, [1], split_string(_, "", "", _)).
flow_raises_unbound(functor, 3, [1, 3], functor(_, f, _)).
flow_raises_unbound(functor, 3, [1, 2], functor(_, _, 2)).
flow_raises_unbound(arg, 3, [2], arg(1, _, _)).
flow_raises_unbound(setarg, 3, [1], setarg(_, f(a), b)).
flow_raises_unbound(setarg, 3, [2], setarg(1, _, b)).
flow_raises_unbound(nb_setarg, 3, [1], nb_setarg(_, f(a), b)).
flow_raises_unbound(nb_setarg, 3, [2], nb_setarg(1, _, b)).
flow_raises_unbound((=..), 2, [1, 2], _ =.. _).
flow_raises_unbound(atomic_list_concat, 2, [1], atomic_list_concat(_, abc)).
flow_raises_unbound(atomic_list_concat, 3, [1, 3], atomic_list_concat(_, '-', _)).
flow_raises_unbound(atomics_to_string, 2, [1], atomics_to_string(_, abc)).
flow_raises_unbound(atomics_to_string, 3, [1, 3], atomics_to_string(_, '-', _)).
flow_raises_unbound(msort, 2, [1], msort(_, _)).
flow_raises_unbound(sort, 2, [1], sort(_, _)).
flow_raises_unbound(keysort, 2, [1], keysort(_, _)).
flow_raises_unbound(nb_getval, 2, [1], nb_getval(_, _)).
flow_raises_unbound(nb_setval, 2, [1], nb_setval(_, 1)).
flow_raises_unbound(format, 1, [1], format(_)).
flow_raises_unbound(format, 2, [1], format(_, [])).
flow_raises_unbound(format, 3, [2], format(atom(_), _, [])).
flow_raises_unbound(tab, 1, [1], tab(_)).
flow_raises_unbound(op, 3, [1], op(_, xfx, foo)).
flow_raises_unbound(op, 3, [2], op(700, _, foo)).
flow_raises_unbound(open, 3, [1], open(_, read, _)).
flow_raises_unbound(exists_file, 1, [1], exists_file(_)).
flow_raises_unbound(exists_directory, 1, [1], exists_directory(_)).
flow_raises_unbound(read_term, 3, [1], read_term(_, _, [])).
flow_raises_unbound(read_file_to_codes, 2, [1], read_file_to_codes(_, _)).
flow_raises_unbound(between, 3, [1], between(_, 3, _)).
flow_raises_unbound(between, 3, [2], between(1, _, _)).
flow_raises_unbound(numlist, 3, [1], numlist(_, 3, _)).
flow_raises_unbound(numlist, 3, [2], numlist(1, _, _)).
flow_raises_unbound(char_type, 2, [1, 2], char_type(_, _)).
flow_raises_unbound(code_type, 2, [1, 2], code_type(_, _)).
flow_raises_unbound(throw, 1, [1], throw(_)).
flow_raises_unbound(assertz, 1, [1], assertz(_)).
flow_raises_unbound(asserta, 1, [1], asserta(_)).
flow_raises_unbound(assert, 1, [1], assert(_)).
flow_raises_unbound(retract, 1, [1], retract(_)).
flow_raises_unbound(clause, 2, [1], clause(_, _)).

%% ARITHMETIC evaluates every variable in an expression: is/2's second
%% argument, and both sides of a comparison
flow_evaluates(is, 2, [2]).
flow_evaluates('<', 2, [1, 2]).
flow_evaluates('>', 2, [1, 2]).
flow_evaluates('=<', 2, [1, 2]).
flow_evaluates('>=', 2, [1, 2]).
flow_evaluates('=:=', 2, [1, 2]).
flow_evaluates('=\\=', 2, [1, 2]).

flow_partial_output(['?'|_], ['-'|_]) :- !.
flow_partial_output([_|Ms], [_|Ds]) :- flow_partial_output(Ms, Ds).
