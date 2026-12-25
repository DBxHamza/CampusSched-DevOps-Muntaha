#!/usr/bin/env bash
# Runs on the CI server: start a build, wait for it, print the important lines.
P=$(grep '^JENKINS_ADMIN_PASSWORD=' ~/credentials.txt | cut -d= -f2-)
J=http://localhost:8080; jar=$(mktemp)
last() { curl -fs -u "admin:$P" "$J/job/campussched/api/json" | python3 -c 'import sys,json;d=json.load(sys.stdin);print(d["nextBuildNumber"])'; }
n=$(last)
crumb=$(curl -fs -c $jar -u "admin:$P" "$J/crumbIssuer/api/xml?xpath=concat(//crumbRequestField,\":\",//crumb)")
curl -fs -o /dev/null -b $jar -u "admin:$P" -H "$crumb" -X POST $J/job/campussched/build
for _ in $(seq 1 200); do r=$(curl -fs -u "admin:$P" $J/job/campussched/$n/api/json) && echo "$r" | grep -q '"building":false' && break; sleep 10; done
echo "$r" | python3 -c 'import sys,json;d=json.load(sys.stdin);print("build",d["number"],d["result"])'
curl -s -u "admin:$P" $J/job/campussched/$n/consoleText | grep -vE "^\s*$" | grep -iE "\{ \(|ERROR|FAIL|denied|QUALITY GATE|passed|Total:|Finished" | cut -c1-220 | tail -40
