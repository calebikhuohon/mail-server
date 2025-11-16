# Mail Server Cheatsheet

Short, copy/paste-friendly commands. Read `README.md` for full explanations.

## Setup Flow

```bash
make requirements                 # Install collections
cp group_vars/all/config.yml.example group_vars/all/config.yml
cp group_vars/all/vault.yml.example group_vars/all/vault.yml
ansible-vault edit group_vars/all/vault.yml && ansible-vault encrypt group_vars/all/vault.yml
vim group_vars/all/vars.yml       # Set IP/user
make check                        # ansible ping + config dump
make deploy                       # or ./setup.sh
```

## Make Targets You’ll Actually Use

```bash
make help                # Discover commands
make deploy              # Full run
make deploy-check        # Dry run / --check
make deploy-role ROLE=dovecot
make check               # Connectivity test
make requirements        # Install collections
make vault-edit|view|rekey
make dns                 # Print DNS to configure
make ssh                 # SSH using vars.yml values
```

## Common Ansible Invocations

```bash
ansible-playbook -i inventory.yml playbook.yml --ask-vault-pass
ansible-playbook -i inventory.yml playbook.yml --tags postgresql --ask-vault-pass
ansible-playbook -i inventory.yml playbook.yml --tags "postfix,dovecot" --ask-vault-pass
ansible-playbook -i inventory.yml playbook.yml --skip-tags letsencrypt --ask-vault-pass
ansible-playbook -i inventory.yml playbook.yml --check --ask-vault-pass
```

## Vault Management

```bash
make vault-create                  # copy + warn if exists
make vault-encrypt                 # encrypt after edits
ansible-vault edit group_vars/all/vault.yml
ansible-vault view group_vars/all/vault.yml
ansible-vault rekey group_vars/all/vault.yml
```

## Frequent Tasks

- **Add mailbox** → update `email_accounts` + `email_passwords`, run `ansible-playbook ... --tags postgresql`.
- **Add alias** → update `email_aliases`, run `--tags postgresql`.
- **Rotate mailbox password** → `doveadm pw -s SHA512-CRYPT`, update DB (`sudo -u postgres psql vmail -c "UPDATE accounts SET password='HASH' WHERE email='user@example.com';"`).
- **Redeploy single service** → `make deploy-role ROLE=rspamd`.
- **Renew certs manually** → `/usr/local/bin/renew-certificates.sh`.
- **Show DNS reminders** → `make dns`.

## SSH + Debug Commands

```bash
make ssh                                    # or ssh root@host
systemctl status postfix dovecot rspamd redis-server postgresql fail2ban
journalctl -u postfix -f
journalctl -u dovecot -f
journalctl -u rspamd -f
tail -f /var/log/mail.log
ss -tlnp | grep -E ':(25|587|993|143|4190)'
rspamc stat && rspamc < sample.eml
fail2ban-client status postfix
sudo -u postgres psql vmail -c "SELECT email, enabled FROM accounts;"
/usr/local/bin/renew-certificates.sh
cat /var/lib/rspamd/dkim/example.com.txt
```

## Queue, DNS, and Service Tests

```bash
mailq && postqueue -p
telnet mail.example.com 25
openssl s_client -connect mail.example.com:587 -starttls smtp
openssl s_client -connect mail.example.com:993
dig example.com MX
dig default._domainkey.example.com TXT
dig _dmarc.example.com TXT
ansible -i inventory.yml mailservers -m ping --ask-vault-pass
```

## Troubleshooting Cheat Codes

- **Can’t send** → check Postfix (`systemctl status postfix`, `journalctl -u postfix -n 50`), auth (`doveadm auth test user@example.com`), queue (`mailq`).
- **Can’t receive** → verify MX, ensure port 25 open (`ss -tlnp | grep :25`), tail `/var/log/mail.log`.
- **Spam weirdness** → `systemctl status rspamd`, `rspamc stat`, adjust `rspamd_spam_threshold` in `group_vars/all/vars.yml`, redeploy `rspamd`.
- **Certificate errors** → `openssl x509 -in /etc/lego/certificates/mail.example.com.crt -text -noout`, rerun LetsEncrypt role or `/usr/local/bin/renew-certificates.sh`.
- **DB issues** → `sudo -u postgres psql vmail`, `\dt`, `SELECT * FROM domains;`, fix perms with `GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO vmail;`.
- **Fail2ban unblock** → `fail2ban-client set postfix unbanip 203.0.113.10`.

## Backups & Disk

```bash
tar czf /root/vmail-$(date +%F).tar.gz /var/vmail
sudo -u postgres pg_dump vmail > /root/vmail-db-$(date +%F).sql
tar czf /root/dkim-$(date +%F).tar.gz /var/lib/rspamd/dkim
tar czf /root/certs-$(date +%F).tar.gz /etc/lego
du -sh /var/vmail/* | sort -h
journalctl --vacuum-time=7d
```

## Quick Online Tests

- [mail-tester.com](https://www.mail-tester.com/)
- [internet.nl/mail](https://internet.nl/mail/)
- [MXToolbox](https://mxtoolbox.com/)
- [dmarcian Inspector](https://dmarcian.com/dmarc-inspector/)
