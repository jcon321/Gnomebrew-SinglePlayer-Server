-- Login accounts the loginserver creates on first login (login.json auto_create_accounts) need
-- defaults for these columns. Was docker/config/db/local/auto_create_login.sql.
alter table tblLoginServerAccounts alter column creationIP set default '127.0.0.1';
alter table tblLoginServerAccounts alter column ForumName set default 'none';
