

echo "Initializing Database"
cd data
# sometimes takp puts sql files directly in zip, sometimes a folder
cd alkabor*

# expose mysql to all IPs (so host can directly talk to db) todo could deny all except docker subnet
sed -i 's/127\.0\.0\.1/0.0.0.0/g' /etc/mysql/mariadb.conf.d/50-server.cnf

service mariadb start 
echo "Drop and create database"
mariadb -e "DROP DATABASE IF EXISTS peq; \
	CREATE DATABASE peq; \
	CREATE USER IF NOT EXISTS 'peq'@'%' identified by 'peqpass'; \
	GRANT ALL PRIVILEGES on *.* to 'peq'@'%';"
echo "Sourcing alkabor..."
for f in alkabor_*.sql; do mariadb --database=peq -e "source $f"; done
echo "Sourcing data_tables..."
for f in data_tables_*.sql; do mariadb --database=peq -e "source $f"; done
echo "Sourcing login_tables..."
for f in login_tables_*.sql; do mariadb --database=peq -e "source $f"; done
echo "Sourcing player_tables..."
for f in player_tables_*.sql; do mariadb --database=peq -e "source $f"; done

echo "Sourcing local development scripts"
cd /config/db/local && for f in *.sql; do mariadb --database=peq -e "source $f"; done

# Required updates that aren't in the main dump yet; one day they may be and this will break
echo "Sourcing required updates missing from dump"
cd /src/utils/sql/git/required
for f in 2025_05_26_Add_Detail_Player_Event_Logging.sql 2025_07_05_player_event_logs_table.sql; do mariadb --database=peq -e "source $f"; done


echo "Preparing environment"
cd /
mkdir src/build/bin/logs
mkdir src/build/bin/shared
echo "Symlinking Maps and quests"
ln -s /Maps src/build/bin/Maps
ln -s /quests src/build/bin/quests
echo "Copying static opcodes"
cp -Rup /src/loginserver/login_util/*.conf src/build/bin
cp -Rup /src/utils/patches/*.conf src/build/bin
echo "Copying env files"
cp -Rup /config/eqemu_config.json src/build/bin
sed -i 's#"exe": "[^"]*"#"exe": "/src/build/bin/zone"#' /src/build/bin/eqemu_config.json
cp -Rup /config/login.json src/build/bin

