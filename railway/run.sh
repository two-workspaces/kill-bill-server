# run_tomcat: Tomcat as an unprivileged user, started again if it dies (a memory kill, say).
# Several deaths in a row end the container, and Railway's restart policy takes over.
pid= stopping=
stop_all() {
	stopping=1
	log "stopping"
	[ -z "$pid" ] || kill -TERM "$pid" 2>/dev/null
}
trap stop_all TERM INT
run_tomcat() {
	local deaths=0 began code
	while :; do
		began=$SECONDS
		setpriv --reuid tomcat --regid tomcat --init-groups \
			env HOME=/var/lib/tomcat /usr/share/tomcat/bin/catalina.sh run &
		pid=$!
		while :; do
			wait "$pid"
			code=$?
			kill -0 "$pid" 2>/dev/null || break
		done
		[ -z "$stopping" ] || exit 0
		[ $((SECONDS - began)) -lt 600 ] || deaths=0
		deaths=$((deaths + 1))
		log "$APP stopped by itself (code $code)$([ $code = 137 ] && echo ', which usually means it ran out of memory'); starting it again"
		[ $deaths -lt 4 ] || exit 1
		sleep 2
	done
}
