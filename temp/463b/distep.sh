cd /home/user/maxon-463-byref; S=/tmp/claude-0/-home-user/3b45cddf-9cc2-5712-9d76-bfd0d5bdaffa/scratchpad/byref
rm -rf temp/463b/gate; cp -r tools/gate temp/463b/gate
python3 - <<'P'
p='temp/463b/gate/suites/suites.maxon'
s=open(p).read()
a=s.index("	export function steps() returns Steps"); b=s.index("	end 'steps'",a)
s=s[:a]+"""	export function steps() returns Steps
		var all = Steps.create(0)
		all.push(Step.make("debug info", lane: debugInfoLane, work: Work.debugInfo))
		return all
"""+s[b:]
open(p,'w').write(s)
P
maxon-bin/.maxon/maxon build temp/463b/gate --output=temp/463b/digate > $S/digate.log 2>&1 || { tail -5 $S/digate.log; exit 1; }
timeout 900 temp/463b/digate suites maxon-bin/.maxon/maxon --part=main > $S/di.log 2>&1; echo "exit $?"; tail -${1:-12} $S/di.log | cut -c1-900
