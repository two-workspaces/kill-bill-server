# The official Kill Bill image, pinned to a release. 0.24 is the line upstream publishes for
# everybody; 0.25 leads to 0.26 and its files aren't public. The wrapper adds what Railway
# needs: generated sign-ins instead of admin/password, tables loaded once and safely, a first
# tenant, no open debugger or JMX port, memory sized from the plan, and a page that says what
# to fix instead of a crash loop.
FROM killbill/killbill:0.24.22

USER root

# Plugins that wait in the image until KILLBILL_PLUGINS names them. Versions for Kill Bill 0.24.
ADD --checksum=sha256:1d9d0ce052748916d416a7f9fc86a02ef0716ec8f80baee612d9626025a9adc3 https://repo1.maven.org/maven2/org/kill-bill/billing/plugin/java/stripe-plugin/8.0.4/stripe-plugin-8.0.4.jar /usr/local/share/railway/plugins/
ADD --checksum=sha256:e9ebd23cf914e64e3b60825ea513bd9375e549aa84920bd25bbb68fb311d8990 https://repo1.maven.org/maven2/org/kill-bill/billing/plugin/java/adyen-plugin/0.10.1/adyen-plugin-0.10.1.jar /usr/local/share/railway/plugins/
ADD --checksum=sha256:212478b8728b4be57c7b647d4b2903dab2502ff4d58f6092273d467ca46d4ed0 https://repo1.maven.org/maven2/org/kill-bill/billing/plugin/java/braintree-plugin/1.0.3/braintree-plugin-1.0.3.jar /usr/local/share/railway/plugins/
ADD --checksum=sha256:a33af0336dd558de608a2222700ae2f4e2cae4c0b44b38b7d600f5d1d06ce4eb https://repo1.maven.org/maven2/org/kill-bill/billing/plugin/java/gocardless-plugin/1.0.2/gocardless-plugin-1.0.2.jar /usr/local/share/railway/plugins/
ADD --checksum=sha256:f56103b537f9295aa393d42dfc9c7f2c48f36396d8211bad7c6f83e16da10b02 https://repo1.maven.org/maven2/org/kill-bill/billing/plugin/java/analytics-plugin/8.1.4/analytics-plugin-8.1.4.jar /usr/local/share/railway/plugins/

COPY railway/common.sh railway/run.sh railway/notice.py /usr/local/share/railway/
COPY railway/plugins.list /usr/local/share/railway/plugins/list
COPY railway/setenv.sh /var/lib/tomcat/bin/setenv.sh
COPY railway/server.xml /var/lib/tomcat/conf/server.xml
COPY railway/logging.properties /var/lib/tomcat/conf/logging.properties
COPY railway/rewrite.config /var/lib/tomcat/conf/Catalina/localhost/rewrite.config
COPY railway/logback-killbill.xml /var/lib/tomcat/webapps/ROOT/WEB-INF/classes/logback.xml
COPY --chmod=0755 railway/killbill-entrypoint railway/collect-sql /usr/local/bin/

# The tables and their changes, taken from this very version. tomcat could become root without
# a password in upstream's image.
RUN set -eux; \
	bash -n /usr/local/bin/killbill-entrypoint; \
	collect-sql /var/lib/tomcat/webapps/ROOT/WEB-INF/lib /usr/local/share/railway/sql; \
	rm /usr/local/bin/collect-sql; \
	sed -i '/^%sudo.*NOPASSWD/d' /etc/sudoers; gpasswd -d tomcat sudo; passwd -l tomcat; \
	chmod 0755 /var/lib/tomcat; chmod 0644 /usr/local/share/railway/plugins/*; \
	rm -f /var/lib/killbill/config/shiro.ini*; \
	mkdir -p /data

ENV KB_ADMIN_PASSWORD= ENV_HOST_IP= LOGSTASH_ENABLED=false
EXPOSE 8080
ENTRYPOINT ["killbill-entrypoint"]
CMD []
