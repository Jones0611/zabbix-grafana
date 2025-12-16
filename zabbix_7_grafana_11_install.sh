#!/bin/bash
# Autor: Raphael Rodrigues
# Ajustes e correções: ChatGPT
# Homologado para Debian 12 LTS

set -e

### VARIÁVEIS ###
DB_NAME="zabbix"
DB_USER="zabbix"
DB_PASS="p455w0rd"
TIMEZONE="America/Sao_Paulo"

echo "🚀 Iniciando instalação Zabbix 7 + Grafana 11"

### Atualização do SO ###
apt update -y
apt upgrade -y

cd /tmp
rm -f *.deb
rm -f /tmp/finish

### Dependências ###
apt install -y wget build-essential
apt install -y apache2 apache2-utils
apt install -y php php-mysql php-cli php-pear php-gmp php-gd
apt install -y php-bcmath php-curl php-xml php-zip
apt install -y mariadb-server mariadb-client
apt install -y snmpd snmp snmptrapd libsnmp-base libsnmp-dev
apt install -y screen figlet toilet cowsay
apt install -y apt-transport-https software-properties-common gpg

### ZABBIX ###
cd /tmp
wget https://repo.zabbix.com/zabbix/7.0/debian/pool/main/z/zabbix-release/zabbix-release_7.0-2+debian12_all.deb
dpkg -i zabbix-release_7.0-2+debian12_all.deb

apt update -y
apt install -y zabbix-server-mysql zabbix-frontend-php zabbix-apache-conf \
               zabbix-sql-scripts zabbix-agent

### BANCO DE DADOS ###
mariadb -uroot <<EOF
CREATE DATABASE ${DB_NAME} CHARACTER SET utf8mb4 COLLATE utf8mb4_bin;
CREATE USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON ${DB_NAME}.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
EOF

echo "📦 Populando banco do Zabbix (pode demorar)..."
zcat /usr/share/zabbix-sql-scripts/mysql/server.sql.gz \
 | mysql --default-character-set=utf8mb4 -u${DB_USER} -p${DB_PASS} ${DB_NAME}

sed -i "s/# DBPassword=/DBPassword=${DB_PASS}/" /etc/zabbix/zabbix_server.conf

### TIMEZONE ###
timedatectl set-timezone ${TIMEZONE}
sed -i "s|Europe/Riga|${TIMEZONE}|g" /etc/apache2/conf-enabled/zabbix.conf

### Apache ###
sed -i 's#/var/www/html#/usr/share/zabbix#g' \
/etc/apache2/sites-available/000-default.conf

systemctl enable zabbix-server zabbix-agent apache2
systemctl restart zabbix-server zabbix-agent apache2

### GRAFANA ###
mkdir -p /etc/apt/keyrings
wget -q -O - https://apt.grafana.com/gpg.key | gpg --dearmor \
 > /etc/apt/keyrings/grafana.gpg

echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" \
 > /etc/apt/sources.list.d/grafana.list

apt update -y
apt install -y grafana

grafana-cli plugins install alexanderzobnin-zabbix-app
systemctl daemon-reload
systemctl enable grafana-server
systemctl start grafana-server

### SNMP MIBS ###
cd /tmp
wget http://ftp.de.debian.org/debian/pool/non-free/s/snmp-mibs-downloader/snmp-mibs-downloader_1.5_all.deb
sleep 20
dpkg -i snmp-mibs-downloader_1.5_all.deb || true
apt install -y smistrip

wget http://pastebin.com/raw.php?i=p3QyuXzZ \
 -O /usr/share/snmp/mibs/ietf/SNMPv2-PDU

touch /tmp/finish

clear
figlet -c "Senha BD"
figlet -c "${DB_PASS}"
figlet -c "FINALIZADO!"

systemctl status zabbix-server | grep Active
