# The official image of Kaui, Kill Bill's admin site, pinned to the release that goes with Kill
# Bill 0.24. Built from the repository's root: docker build -f kaui/Dockerfile .
FROM killbill/kaui:4.0.36

USER root

COPY railway/common.sh railway/run.sh railway/notice.py /usr/local/share/railway/
COPY railway/setenv.sh /var/lib/tomcat/bin/setenv.sh
COPY railway/server.xml /var/lib/tomcat/conf/server.xml
COPY railway/logging.properties /var/lib/tomcat/conf/logging.properties
COPY railway/rewrite-kaui.config /var/lib/tomcat/conf/Catalina/localhost/rewrite.config
COPY railway/logback-kaui.xml /var/lib/tomcat/webapps/ROOT/WEB-INF/classes/logback.xml
COPY railway/railway.rb /var/lib/tomcat/webapps/ROOT/WEB-INF/config/initializers/zz_railway.rb
COPY --chmod=0755 railway/kaui-entrypoint /usr/local/bin/

# The build stops when Kaui changes its tables, so an upgrade can't miss that.
RUN set -eux; \
	bash -n /usr/local/bin/kaui-entrypoint; \
	mkdir -p /usr/local/share/railway/sql; \
	cp /var/lib/tomcat/webapps/ROOT/WEB-INF/gems/gems/kaui-*/db/ddl.sql /usr/local/share/railway/sql/kaui.sql; \
	echo "ffd7202716d1a408a528d70b8956dff50d575d637c7b45e7ba946bfbcb748c2e  /usr/local/share/railway/sql/kaui.sql" | sha256sum -c; \
	sed -i '/^%sudo.*NOPASSWD/d' /etc/sudoers; gpasswd -d tomcat sudo; passwd -l tomcat; \
	chmod 0755 /var/lib/tomcat

ENV ENV_HOST_IP= LOGSTASH_ENABLED=false
EXPOSE 8080
ENTRYPOINT ["kaui-entrypoint"]
CMD []
