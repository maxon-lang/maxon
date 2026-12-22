temp/463b/probe.sh ${3:-maxon-bin/.maxon/maxon} $1 $2 | grep -v "exit\|no-code"
