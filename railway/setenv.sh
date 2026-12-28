# Read by catalina.sh with plain sh. Replaces upstream's: that one opens a debugger (12345) and JMX (8000) without a password,
# writes a heap dump and garbage collector logs to disk, and asks for a 2 GB heap.
CATALINA_OPTS="-Xms${JAVA_XMS:-64}m
	-Xmx${JAVA_XMX}m
	-XX:MaxMetaspaceSize=${JAVA_METASPACE}m
	-XX:ReservedCodeCacheSize=${JAVA_CODE_CACHE}m
	-Xss${JAVA_STACK:-512k}
	-XX:+Use${JAVA_GC}GC
	-XX:+ExitOnOutOfMemoryError
	-XX:-OmitStackTraceInFastThrow
	-Djava.security.egd=file:/dev/./urandom
	-Djava.awt.headless=true
	-Duser.timezone=GMT
	-Dorg.apache.tomcat.util.digester.PROPERTY_SOURCE=org.apache.tomcat.util.digester.EnvironmentPropertySource
	-Dcom.sun.xml.bind.v2.bytecode.ClassTailor.noOptimize=true
	${JAVA_EXTRA_OPTS:-}"
export CATALINA_OPTS
# upstream's mapping of KILLBILL_* and KAUI_* variables to settings
. "$CATALINA_BASE/bin/setenv2.sh"
CATALINA_OPTS="$(echo $CATALINA_OPTS)"
export CATALINA_OPTS
