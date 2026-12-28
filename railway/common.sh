# Shared by the Kill Bill and Kaui start scripts. Expects APP, HEALTH and KEPT to be set.
log() { echo "railway: $*"; }
esc() { printf '%s' "$1" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'; }

notice_dir=/tmp/railway-notice
page=
# write_page TITLE BODY [pending]
write_page() {
	log "$1. $(printf '%s' "$2" | sed 's/<script>.*<\/script>//; s/<[^>]*>//g')"
	mkdir -p $notice_dir
	cat >$notice_dir/page <<-PAGE
		<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
		<title>$APP: $1</title>
		<body style="font:16px/1.5 system-ui,sans-serif;max-width:40em;margin:4em auto;padding:0 1em">
		<h1>$1</h1>
		<p>$2</p>
		<p style="color:#555">$APP isn't running right now. $KEPT</p>
		</body></html>
	PAGE
	printf '%s' "$1" >$notice_dir/page.title
	rm -f $notice_dir/page.pending
	[ -z "${3:-}" ] || : >$notice_dir/page.pending
	chmod -R a+rX $notice_dir
}
# env -i: this process needs none of the service's secrets.
serve_page() {
	exec setpriv --reuid nobody --regid nogroup --clear-groups env -i PATH="$PATH" \
		python3 -I /usr/local/share/railway/notice.py $notice_dir/page "$PORT" "$HEALTH"
}
placeholder() {
	write_page "$1" "$2" "${3-pending}"
	[ -n "$page" ] && kill -0 "$page" 2>/dev/null && return
	(serve_page) &
	page=$!
}
stop_page() {
	[ -n "$page" ] || return 0
	kill "$page" 2>/dev/null
	wait "$page" 2>/dev/null
	page=
}
# notice TITLE BODY: the page stays until the owner changes something and redeploys.
notice() {
	stop_page
	write_page "$1" "$2"
	serve_page
}
reload='<script>setTimeout(()=>location.reload(),15000)</script>'

case "${PORT:-}" in '' | *[!0-9]*) export PORT=8080 ;; esac

# Memory this service may use, in MB. A Railway replica that runs as a VM has no cgroup limit
# on some boots and starts with about half its limit as RAM, so there $mem is only a hint.
limit=$(cat /sys/fs/cgroup/memory.max 2>/dev/null || echo max)
if [[ $limit =~ ^[0-9]+$ ]] && [ "$limit" -lt $((1 << 40)) ]; then
	mem=$((limit / 1048576))
	measured=1
else
	mem=$(awk '/^MemTotal:/ { print int($2 / 1024) }' /proc/meminfo)
	measured=
fi

# need NAME PATTERN MIN HINT: a variable that must be set, long enough and free of characters
# that the settings files can't hold. The value itself is never shown.
need() {
	local value=${!1:-}
	if [ -z "$value" ]; then
		notice "Set $1" "The service variable <b>$1</b> is empty. $4 Set it and redeploy."
	elif ! [[ $value =~ ^[$2]+$ ]] || [ ${#value} -lt "$3" ]; then
		notice "Fix $1" "The service variable <b>$1</b> must be at least $3 characters long and use only letters, digits and <code>. _ ~ -</code>. $4 Change it and redeploy."
	fi
}

db() { MYSQL_PWD=$DB_PASSWORD mysql --protocol=tcp --connect-timeout=5 -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$@"; }

check_db_variables() {
	DB_PORT=${DB_PORT:-3306}
	local v
	for v in DB_HOST DB_NAME DB_USER; do
		need $v 'A-Za-z0-9._-' 1 "The template takes it from the MariaDB service."
	done
	need DB_PORT '0-9' 1 "It is normally <code>3306</code>."
	need DB_PASSWORD 'A-Za-z0-9._~-' 1 "The template takes it from the MariaDB service."
}

# On a first deploy the database may still be starting. A refused password gets a page that
# stays until the variables are fixed.
wait_for_db() {
	local i=0 out body
	while ! out=$(db -N -e "USE \`$DB_NAME\`" 2>&1); do
		case $out in
		*"ERROR 1045"* | *"ERROR 1044"* | *"ERROR 1698"*)
			# A redeploy with a new password reaches this service before MariaDB has taken it.
			[ $i -lt 24 ] || notice "MariaDB refused the sign-in" "MariaDB at <code>$(esc "$DB_HOST")</code> doesn't accept <b>DB_USER</b> with <b>DB_PASSWORD</b> for the database <code>$(esc "$DB_NAME")</code>. Set them back to the MariaDB service's values, redeploy MariaDB and then this service."
			;;
		esac
		[ $((i % 12)) = 0 ] && log "waiting for MariaDB at $DB_HOST: $(printf '%s' "$out" | tail -n 1)"
		body="MariaDB at <code>$(esc "$DB_HOST")</code> doesn't answer yet. On a first deploy this takes a minute. If it lasts, check that the MariaDB service is running and that <b>DB_HOST</b> is its private address. $APP starts by itself once MariaDB answers.$reload"
		[ $i = 2 ] && placeholder "Waiting for MariaDB" "$body"
		# Railway shows only a deploy that passes its health check, so before the check gives up
		# the page starts passing it: otherwise nobody would ever see what is wrong.
		[ $SECONDS -gt "${DEPENDENCY_WAIT_SECONDS:-420}" ] && [ -e $notice_dir/page.pending ] &&
			placeholder "Waiting for MariaDB" "$body" ""
		i=$((i + 1))
		sleep 5
	done
}

# Upstream leaves the tables to the owner. railway_schema records each file that was loaded, so
# a start that was cut short is finished by the next one and nothing is ever loaded twice.
schema_init() {
	db "$DB_NAME" -e "CREATE TABLE IF NOT EXISTS railway_schema (name varchar(190) NOT NULL PRIMARY KEY, state varchar(16) NOT NULL, updated timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP)"
}
schema_state() { db -N "$DB_NAME" -e "SELECT state FROM railway_schema WHERE name='$1'"; }
schema_mark() { db "$DB_NAME" -e "REPLACE INTO railway_schema (name, state) VALUES ('$1', '$2')"; }
# schema_mark_done NAME...: in one statement; these take a connection each otherwise.
schema_mark_done() {
	local n values=
	for n in "$@"; do values="$values,('$n','done')"; done
	[ -z "$values" ] || db "$DB_NAME" -e "REPLACE INTO railway_schema (name, state) VALUES ${values#,}"
}
schema_done() { db -N "$DB_NAME" -e "SELECT name FROM railway_schema WHERE state='done'"; }
# load_sql NAME FILE: a file cut short is loaded again past the statements that already took
# effect ("already exists"); any other failure is reported.
load_sql() {
	local state force= out
	state=$(schema_state "$1") || return 1
	[ "$state" = done ] && return 0
	[ "$state" = loading ] && force=--force
	schema_mark "$1" loading || return 1
	out=$(db $force "$DB_NAME" <"$2" 2>&1)
	if [ -n "$(printf '%s\n' "$out" | grep -vE '^ERROR (1050|1060|1061|1062|1091) ')" ]; then
		log "loading $1: $(printf '%s' "$out" | tail -n 3)"
		return 1
	fi
	[ -z "$out" ] || [ -n "$force" ] || { log "loading $1: $(printf '%s' "$out" | tail -n 3)"; return 1; }
	schema_mark "$1" done
}
