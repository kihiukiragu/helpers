#!/bin/bash
# Add or remove participants of an OpenOLAT test or course. Usage: see README.md
log=$HOME/logs/quiz-access.log
mkdir -p "$HOME/logs"
exec > >(tee -a "$log") 2>&1

case ${1:-} in
    add)    method=PUT ;;
    remove) method=DELETE ;;
    *)      set -- ;;
esac
if [ $# -lt 3 ]; then
    echo "usage: $0 add|remove <entry-key> <identity-key>..."
    exit 1
fi
action=$1 entry=$2
shift 2

failed=0
for id in "$@"; do
    for try in $(seq 30); do
        code=$(curl -s -m 30 -o /dev/null -w '%{http_code}' -X "$method" -K "$HOME/.olat-api" \
            "http://localhost:8088/restapi/repo/entries/$entry/participants/$id")
        [ "$code" = 200 ] && break
        sleep 60
    done
    echo "$(date -u '+%F %T') UTC $action $id entry $entry: HTTP $code"
    [ "$code" = 200 ] || failed=1
done
if [ $failed != 0 ]; then
    echo "FAILED: $action them by hand under Members management"
    exit 1
fi

# a finished 'add' job removes its own cron line; the last one also removes the API key
if [ "$action" = add ] && crontab -l 2>/dev/null | grep -q "quiz-access.sh add $entry "; then
    crontab -l | grep -v "quiz-access.sh add $entry " | crontab -
    if ! crontab -l | grep -q 'quiz-access.sh add'; then
        rm -f "$HOME/.olat-api"
        echo "no jobs left; API key removed from the server"
    fi
fi
