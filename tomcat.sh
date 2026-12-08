#!/bin/bash
set -euo pipefail

TOMCAT_VERSION="11.0.29"
TOMCAT_DIR="apache-tomcat-${TOMCAT_VERSION}"
TOMCAT_ARCHIVE="${TOMCAT_DIR}.tar.gz"
TOMCAT_URL="https://dlcdn.apache.org/tomcat/tomcat-11/v${TOMCAT_VERSION}/bin/${TOMCAT_ARCHIVE}"

if command -v dnf >/dev/null 2>&1; then
  dnf install -y java-21-amazon-corretto tar gzip openssl wget
else
  echo "This script requires Amazon Linux with dnf." >&2
  exit 1
fi

wget -q -O "${TOMCAT_ARCHIVE}" "${TOMCAT_URL}"
tar -xzf "${TOMCAT_ARCHIVE}"

TOMCAT_USERS="${TOMCAT_DIR}/conf/tomcat-users.xml"
MANAGER_CONTEXT="${TOMCAT_DIR}/webapps/manager/META-INF/context.xml"

# Remove only the manager RemoteAddrValve restriction so the manager app can be
# reached through its web interface. The surrounding XML comments remain valid.
sed -i '\|^[[:space:]]*<Valve className="org.apache.catalina.valves.RemoteAddrValve"|,/^[[:space:]]*\/>[[:space:]]*$/d' "${MANAGER_CONTEXT}"

# Add or update the manager credentials without relying on line numbers.
MANAGER_PASSWORD="$(openssl rand -hex 16)"
TMP_USERS="$(mktemp)"
awk -v password="${MANAGER_PASSWORD}" '
  BEGIN {
    print_roles = 1
  }
  /<role[[:space:]]+rolename="manager-gui"\/?>/ { print_roles = 0 }
  /<role[[:space:]]+rolename="manager-script"\/?>/ { print_roles = 0 }
  /<user[[:space:]].*username="tomcat"/ { next }
  /<\/tomcat-users>/ {
    print "  <role rolename=\"manager-gui\"/>"
    print "  <role rolename=\"manager-script\"/>"
    print "  <user username=\"tomcat\" password=\"" password "\" roles=\"manager-gui,manager-script\"/>"
  }
  { print }
' "${TOMCAT_USERS}" > "${TMP_USERS}"
mv "${TMP_USERS}" "${TOMCAT_USERS}"

"${TOMCAT_DIR}/bin/startup.sh"

echo "Tomcat ${TOMCAT_VERSION} is starting."
echo "Manager username: tomcat"
echo "Manager password: ${MANAGER_PASSWORD}"
