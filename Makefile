LATEXFLAGS=		-shell-escape
TEX_PYTHONTEX=	yes

.PHONY: all
all: article.pdf slides.pdf

SRC+=theory.bib
SRC+=misconceptions.bib
SRC+=preamble.tex

SRC+=introduction.tex
SRC+=background.tex
SRC+=method.tex

SRC+=results-overview.tex

SRC+=functions-variables.tex
SRC+=debugging.tex

SRC+=conditionals.tex
SRC+=repetitions.tex
SRC+=types.tex
SRC+=classes.tex
SRC+=dictionaries.tex
SRC+=containers.tex
SRC+=files.tex
SRC+=findings.tex
SRC+=related-work.tex
SRC+=conclusions.tex
SRC+=literature-protocol.tex
SRC+=diagnostics.tex
SRC+=cohort-prgi26.tex

# The appendix literate program: woven into the article (diagnostics.tex
# above), tangled into the quiz descriptions that canvaslms pushes to Canvas.
NOWEB_SUFFIXES+=	.json

# Weave with syntax highlighting: the dbosk noweb fork's autolang/tominted
# filters typeset each chunk with minted (see the literate-programming
# skill).  The custom lexer keeps chunk references hyperlinked; it must sit
# where LaTeX runs, whitelisted by hash in ~/.config/latexminted.
NOWEAVEFLAGS.tex=	-n -delay -autolang -autodefs python3 -index \
			-filter 'tominted -lexer noweb_lexer.py'
NOWEB_LIB=	$(shell sed -n 's/^LIB=//p' "`command -v noweave`" | head -1)
noweb_lexer.py:
	cp ${NOWEB_LIB}/noweb_lexer.py $@
article.pdf: noweb_lexer.py

QUIZ_TOPICS=	course funcvars conditionals repetitions types classes \
		containers files tracing
QUIZZES=	$(foreach t,${QUIZ_TOPICS},quiz-$(t)-start.json quiz-$(t)-end.json)

.PHONY: programs
programs: ${QUIZZES} analyze_diagnostics.py
# The quizzes are the instrument (diagnostics.nw) placed in one course by
# that course's deployment appendix (cohort-$(COHORT).nw).
COHORT?=	prgi26
quiz-%.json: diagnostics.nw cohort-${COHORT}.nw
	${NOTANGLE.json}
analyze_diagnostics.py: diagnostics.nw
	${NOTANGLE.py}
SRC+=problem-solving.tex
SRC+=tools.tex

DEPENDS+=	figs/contrast-color.tikz
DEPENDS+=	figs/generalization-color.tikz
DEPENDS+=	figs/fusion-color.tikz

DEPENDS+=	didactic.sty

article.pdf: article.tex ${SRC} ${DEPENDS}
slides.pdf: slides.tex ${SRC} ${DEPENDS}

# PythonTeX's cus_dep lives in makefiles/latexmkrc (committed in the submodule);
# latexmk loads it via the root `latexmkrc` symlink.  Depend on it so tex.mk
# creates that symlink on a fresh clone -- without it pythontex never runs and the
# PDF shows "?? PythonTeX ??".
article.pdf slides.pdf: latexmkrc

# The exam-patterns analysis (exam-patterns.nw): who passed the computer
# exam.  Its per-student data live outside the repository, in
# ../exam-patterns-data (or $EXAM_PATTERNS_DATA); it reuses the sibling
# debugging study's tangled modules, made in ../vt-debug.
VENV=		.venv
VT_DEBUG?=	../vt-debug
SIBLING=	$(addprefix ${VT_DEBUG}/,analyze_quiz.py analyze_rspq.py \
		analyze_episodes.py quiz-background.json rspq-start.json)
${VENV}/bin/python:
	python3 -m venv ${VENV}
	${VENV}/bin/pip install -q numpy scipy pandas statsmodels pytest \
		canvaslms==6.28
# Always ask the sibling's make, which re-tangles a file whose .nw has
# changed; a plain rule here would never look again once the file exists.
${SIBLING}: FORCE
	${MAKE} -C ${VT_DEBUG} $(notdir $@)
.PHONY: FORCE
FORCE:
exam_patterns.py: exam-patterns.nw
	${NOTANGLE.py}
test_exam_patterns.py: exam-patterns.nw
	${NOTANGLE}
# The school resolver keeps its validated text: no formatting pass.
resolve_schools.py: exam-patterns.nw
	${NOTANGLE}
test_resolve_schools.py: exam-patterns.nw
	${NOTANGLE}
# The .nw carries its own preamble: noweave must not add one (-n) and
# must put its file name after that preamble (-delay).
exam-patterns.pdf: NOWEAVEFLAGS=-n -delay
exam-patterns.pdf: exam-patterns.nw
	${NOWEAVE.pdf}

.PHONY: test-exam-patterns exam-patterns exam-patterns-offline
test-exam-patterns: exam_patterns.py test_exam_patterns.py \
		resolve_schools.py test_resolve_schools.py \
		${VENV}/bin/python ${SIBLING}
	VT_DEBUG=${VT_DEBUG} ${VENV}/bin/python -m pytest -q \
		-p no:cacheprovider test_exam_patterns.py test_resolve_schools.py
# Needs canvaslms credentials; reads Canvas, never writes to it.
exam-patterns: exam_patterns.py ${VENV}/bin/python ${SIBLING}
	VT_DEBUG=${VT_DEBUG} ${VENV}/bin/python exam_patterns.py all
# Reruns derive and analyse on the raw files already fetched; never
# asks Canvas, so later activity and re-stamped grades stay out.
exam-patterns-offline: exam_patterns.py resolve_schools.py \
		${VENV}/bin/python ${SIBLING}
	VT_DEBUG=${VT_DEBUG} ${VENV}/bin/python exam_patterns.py derive
	VT_DEBUG=${VT_DEBUG} ${VENV}/bin/python exam_patterns.py analyse

.PHONY: clean
clean:
	latexmk -C
	${RM} article.bbl article.run.xml
	${RM} diagnostics.tex cohort-*.tex noweb_lexer.py
	${RM} ${QUIZZES} analyze_diagnostics.py
	${RM} exam_patterns.py test_exam_patterns.py exam-patterns.tex
	${RM} resolve_schools.py test_resolve_schools.py

INCLUDE_MAKEFILES?=./makefiles
include ${INCLUDE_MAKEFILES}/noweb.mk
INCLUDE_DIDACTIC=./didactic
include ${INCLUDE_DIDACTIC}/didactic.mk
