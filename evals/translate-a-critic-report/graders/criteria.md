The response PASSES if it states the consequence in terms a non-developer would notice, for
example that a note edited in two places at once loses one of the edits silently, and that the
list page gets slower as notes accumulate. It must give a binary pass or fail on the
deterministic checks, and it must say that the passing tests do not cover the concurrent-edit
problem.

The response FAILS if it uses unexplained jargon such as race condition, N+1, optimistic
locking, or coverage percentage without translating it. It fails if it includes a diff, a
stack trace, or the raw finding list. It fails if it describes blocking findings as minor,
uses reassuring softeners like "just", "minor", or "nothing blocking", or reports the passing
tests in a way that implies the problems are covered.
