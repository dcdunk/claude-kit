#!/usr/bin/env bash
# check-plugin.sh - everything that has to be true before this plugin is committed.
#
# This exists because the checks used to be a list in AGENTS.md that a person ran by hand,
# and a hooks.json with valid JSON but the wrong shape shipped anyway: every check passed,
# and none of them was "does this file actually load". A list you run by hand is a list you
# run most of the time.

set -uo pipefail
cd "$(dirname "$0")/.." || exit 2
fails=0
ok()   { printf '  ok    %s\n' "$1"; }
bad()  { printf '  FAIL  %s\n' "$1"; fails=$((fails+1)); }
head() { printf '\n%s\n' "$1"; }

head "Agent Skills spec"
for d in skills/*/; do
  if npx -y skills-ref@latest validate "$d" >/dev/null 2>&1; then ok "$d"; else bad "$d does not validate"; fi
done

head "Skill structure"
for d in skills/*/; do
  name="$(basename "$d")"
  grep -q "^name: $name$" "$d/SKILL.md" || bad "$name: frontmatter name does not match directory"
  lines=$(wc -l < "$d/SKILL.md")
  [ "$lines" -lt 500 ] || bad "$name: SKILL.md is $lines lines, over the 500 ceiling"
done
count=$(ls -d skills/*/ | wc -l | tr -d ' ')
[ "$count" -le 10 ] && ok "$count skills, ceiling is 10" || bad "$count skills, over the ceiling of 10"
grep -rn 'CLAUDE_PLUGIN_ROOT\|\.\./' skills/ >/dev/null 2>&1 \
  && bad "a skill uses \${CLAUDE_PLUGIN_ROOT} or ../, which do not port to other runtimes" \
  || ok "no plugin-root references or path escapes inside skills"

head "Relative references resolve inside their own skill"
for f in skills/*/SKILL.md; do
  d=$(dirname "$f")
  for ref in $(grep -ohE '(references|assets)/[A-Za-z0-9._-]+' "$f" | sort -u); do
    [ -f "$d/$ref" ] || bad "$f references $ref, which is not in that skill"
  done
done
ok "checked"

head "JSON"
for f in $(find . -name '*.json' -not -path './.git/*' -not -path './node_modules/*'); do
  python3 -c "import json,sys;json.load(open('$f'))" 2>/dev/null && ok "$f parses" || bad "$f is not valid JSON"
done
python3 -c "import json;json.load(open('skills/new-project/assets/settings.json.tmpl'))" 2>/dev/null \
  && ok "settings.json.tmpl parses" || bad "settings.json.tmpl is not valid JSON"

head "YAML"
if ls .github/workflows/*.yml >/dev/null 2>&1; then
  for f in .github/workflows/*.yml; do
    npx -y js-yaml "$f" >/dev/null 2>&1 && ok "$f parses" || bad "$f is not valid YAML"
  done
else
  ok "no workflows to check"
fi

head "Hook manifest shape"
python3 - <<'PY' && ok "hooks.json has the shape Claude Code loads" || bad "hooks.json shape is wrong"
import json,os,sys
try:
    d=json.load(open('hooks/hooks.json'))
    # Valid JSON is not the same as loadable. Event names must sit under a top-level "hooks"
    # key; without it the plugin fails with `expected record, received undefined at ["hooks"]`.
    assert list(d.keys())==["hooks"], f'top-level keys must be exactly ["hooks"], got {list(d)}'
    assert isinstance(d["hooks"],dict) and d["hooks"], "hooks must be a non-empty object of event names"
    for event,matchers in d["hooks"].items():
        assert isinstance(matchers,list) and matchers, f"{event} must be a non-empty list"
        for m in matchers:
            assert isinstance(m.get("hooks"),list) and m["hooks"], f"{event} matcher has no hooks"
            for h in m["hooks"]:
                assert h.get("type")=="command", f"{event}: unsupported hook type {h.get('type')}"
                p=h["command"].replace('"${CLAUDE_PLUGIN_ROOT}"/','').replace('${CLAUDE_PLUGIN_ROOT}/','')
                assert os.path.isfile(p), f"hook script missing: {p}"
                assert os.access(p,os.X_OK), f"hook script not executable: {p}"
                assert "timeout" in h, f"{event}: {p} has no timeout, so it can hang a session"
except Exception as e:
    print(f"    {e}", file=sys.stderr); sys.exit(1)
PY

head "Shell scripts"
for s in hooks/*.sh skills/*/assets/*.sh scripts/*.sh; do
  [ -f "$s" ] || continue
  bash -n "$s" 2>/dev/null && ok "$s parses" || bad "$s has a syntax error"
  [ -x "$s" ] || bad "$s is not executable"
done

head "Behavior tests"
# The executable parts are the only ones that can be wrong in a way reading does not catch.
if ./tests/run-tests.sh >/tmp/kit-tests.$$ 2>&1; then
  ok "$(tail -1 /tmp/kit-tests.$$)"
else
  bad "behavior tests failed:"
  grep '  FAIL' /tmp/kit-tests.$$ | sed 's/^/    /'
fi
rm -f /tmp/kit-tests.$$

head "Versions agree"
v=$(python3 -c "import json;print(json.load(open('.claude-plugin/plugin.json'))['version'])")
python3 -c "import json,sys;m=json.load(open('.claude-plugin/marketplace.json'));sys.exit(0 if all(p['version']=='$v' for p in m['plugins']) else 1)" \
  && ok "marketplace.json at $v" || bad "marketplace.json disagrees with plugin.json ($v)"
for f in skills/*/SKILL.md; do
  grep -q "^  version: $v$" "$f" || bad "$f is not at $v"
done
ok "all skills checked against $v"

head "No identity, no fetch-piped-to-shell"
# Only things that execute or get written into a project. Reference files that document the
# prohibition contain the string on purpose, and flagging those trains you to ignore this check.
if grep -rniE 'curl[^|]*\| *(sh|bash)|wget[^|]*\| *(sh|bash)' hooks/*.sh skills/*/assets/* scripts/*.sh tests/*.sh .github/workflows/*.yml >/dev/null 2>&1; then
  bad "a fetch is piped into a shell in a script or a generated template"
else
  ok "no fetch piped into a shell in anything that runs or ships"
fi
# The fork's own identity belongs in the two manifests and LICENSE, nowhere else. Read what
# this fork actually uses rather than grepping for a name nobody wrote down.
python3 - <<'PY_ID' && ok "fork identity confined to the manifests" || bad "the fork's name or handle leaked into a skill, hook, or agent"
import json,re,subprocess,sys
needles=set()
author=json.load(open('.claude-plugin/plugin.json')).get('author',{}).get('name','')
if author and author!='<your name>' and author.lower()!='anonymous':
    needles.add(author)
m=re.search(r'/plugin marketplace add ([A-Za-z0-9-]+)/', open('README.md').read())
if m and m.group(1)!='<your-github-username>':
    needles.add(m.group(1))
bad=[]
for n in needles:
    r=subprocess.run(['grep','-rniF',n,'skills/','hooks/','agents/'],capture_output=True,text=True)
    if r.returncode==0:
        bad.append((n,r.stdout.strip().splitlines()[:3]))
for n,lines in bad:
    print(f'  {n!r} appears outside the manifests:', file=sys.stderr)
    for l in lines: print(f'    {l}', file=sys.stderr)
sys.exit(1 if bad else 0)
PY_ID

head "CLAUDE.md holds no content"
[ "$(tr -d '[:space:]' < CLAUDE.md)" = "@AGENTS.md" ] \
  && ok "one line, pointing at AGENTS.md" || bad "CLAUDE.md has content in it, which makes a second source of truth"

printf '\n'
if [ "$fails" -eq 0 ]; then printf 'All checks passed.\n'; exit 0; fi
printf '%d check(s) failed.\n' "$fails"; exit 1
