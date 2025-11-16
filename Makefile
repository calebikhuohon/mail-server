.PHONY: help install check deploy test clean vault-edit vault-view requirements

# Colors
BLUE := \033[0;34m
GREEN := \033[0;32m
YELLOW := \033[1;33m
NC := \033[0m # No Color

help: ## Show this help message
	@echo "$(BLUE)Mail Server Automation - Available Commands$(NC)"
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  $(GREEN)%-20s$(NC) %s\n", $$1, $$2}'
	@echo ""

requirements: ## Install required Ansible collections
	@echo "$(YELLOW)Installing Ansible collections...$(NC)"
	ansible-galaxy collection install -r requirements.yml

check: ## Check Ansible configuration and connectivity
	@echo "$(YELLOW)Checking Ansible configuration...$(NC)"
	ansible-config dump --only-changed
	@echo ""
	@echo "$(YELLOW)Testing connection to mail server...$(NC)"
	ansible -i inventory.yml mailservers -m ping --ask-vault-pass

deploy: ## Deploy the complete mail server
	@echo "$(YELLOW)Deploying mail server...$(NC)"
	ansible-playbook -i inventory.yml playbook.yml --ask-vault-pass

deploy-check: ## Dry run deployment (check mode)
	@echo "$(YELLOW)Running deployment in check mode...$(NC)"
	ansible-playbook -i inventory.yml playbook.yml --check --ask-vault-pass

deploy-role: ## Deploy a specific role (usage: make deploy-role ROLE=postfix)
	@if [ -z "$(ROLE)" ]; then \
		echo "$(YELLOW)Usage: make deploy-role ROLE=<role_name>$(NC)"; \
		echo "Available roles: common, unbound, nginx, letsencrypt, postgresql, postfix, dovecot, rspamd, fail2ban"; \
		exit 1; \
	fi
	@echo "$(YELLOW)Deploying $(ROLE) role...$(NC)"
	ansible-playbook -i inventory.yml playbook.yml --tags $(ROLE) --ask-vault-pass

vault-create: ## Create and encrypt vault file from example
	@if [ -f group_vars/all/vault.yml ]; then \
		echo "$(YELLOW)Vault file already exists!$(NC)"; \
		exit 1; \
	fi
	@echo "$(YELLOW)Creating vault file from example...$(NC)"
	cp group_vars/all/vault.yml.example group_vars/all/vault.yml
	@echo "$(GREEN)Edit group_vars/all/vault.yml with your passwords, then run 'make vault-encrypt'$(NC)"

vault-encrypt: ## Encrypt the vault file
	@echo "$(YELLOW)Encrypting vault file...$(NC)"
	ansible-vault encrypt group_vars/all/vault.yml

vault-decrypt: ## Decrypt the vault file
	@echo "$(YELLOW)Decrypting vault file...$(NC)"
	ansible-vault decrypt group_vars/all/vault.yml

vault-edit: ## Edit encrypted vault file
	@echo "$(YELLOW)Opening vault for editing...$(NC)"
	ansible-vault edit group_vars/all/vault.yml

vault-view: ## View encrypted vault file
	@echo "$(YELLOW)Viewing vault contents...$(NC)"
	ansible-vault view group_vars/all/vault.yml

vault-rekey: ## Change vault password
	@echo "$(YELLOW)Changing vault password...$(NC)"
	ansible-vault rekey group_vars/all/vault.yml

test: ## Run syntax check and linting
	@echo "$(YELLOW)Running syntax check...$(NC)"
	ansible-playbook -i inventory.yml playbook.yml --syntax-check
	@echo "$(GREEN)Syntax check passed!$(NC)"

verify: ## Verify mail server after deployment
	@echo "$(YELLOW)Verifying mail server services...$(NC)"
	@echo "$(BLUE)Run these commands on your server:$(NC)"
	@echo ""
	@echo "  systemctl status postfix dovecot rspamd postgresql nginx"
	@echo "  journalctl -u postfix -n 20"
	@echo "  ss -tlnp | grep -E ':(25|587|993|143)'"
	@echo ""
	@echo "$(BLUE)Test online at:$(NC)"
	@echo "  https://www.mail-tester.com/"
	@echo "  https://internet.nl/mail/"

logs: ## Show how to view logs on the server
	@echo "$(BLUE)To view logs on the server, SSH and run:$(NC)"
	@echo ""
	@echo "  $(GREEN)# All mail logs$(NC)"
	@echo "  tail -f /var/log/mail.log"
	@echo ""
	@echo "  $(GREEN)# Postfix logs$(NC)"
	@echo "  journalctl -u postfix -f"
	@echo ""
	@echo "  $(GREEN)# Dovecot logs$(NC)"
	@echo "  journalctl -u dovecot -f"
	@echo ""
	@echo "  $(GREEN)# Rspamd logs$(NC)"
	@echo "  journalctl -u rspamd -f"
	@echo ""
	@echo "  $(GREEN)# Fail2ban status$(NC)"
	@echo "  fail2ban-client status"

dns: ## Show DNS records that need to be configured
	@echo "$(BLUE)Required DNS Records:$(NC)"
	@echo ""
	@echo "$(YELLOW)A Records:$(NC)"
	@echo "  mail.example.com        → YOUR_SERVER_IP"
	@echo "  smtp.example.com        → YOUR_SERVER_IP"
	@echo "  imap.example.com        → YOUR_SERVER_IP"
	@echo "  mta-sts.example.com     → YOUR_SERVER_IP"
	@echo "  autoconfig.example.com  → YOUR_SERVER_IP"
	@echo "  rspamd.example.com      → YOUR_SERVER_IP"
	@echo ""
	@echo "$(YELLOW)MX Record:$(NC)"
	@echo "  example.com → mail.example.com (priority 10)"
	@echo ""
	@echo "$(YELLOW)TXT Records:$(NC)"
	@echo "  example.com             → \"v=spf1 mx ~all\""
	@echo "  _dmarc.example.com      → \"v=DMARC1; p=quarantine; rua=mailto:postmaster@example.com\""
	@echo "  _mta-sts.example.com    → \"v=STSv1; id=TIMESTAMP\""
	@echo ""
	@echo "$(YELLOW)DKIM Record (get from server):$(NC)"
	@echo "  default._domainkey.example.com → (see server file)"
	@echo ""
	@echo "$(BLUE)To get DKIM key, SSH to server and run:$(NC)"
	@echo "  cat /var/lib/rspamd/dkim/example.com.txt"
	@echo ""
	@echo "$(YELLOW)Note: Replace 'example.com' with your actual domain from config.yml$(NC)"

clean: ## Clean up temporary files
	@echo "$(YELLOW)Cleaning temporary files...$(NC)"
	@find . -name "*.retry" -delete
	@find . -name "__pycache__" -type d -exec rm -rf {} + 2>/dev/null || true
	@find . -name "*.pyc" -delete
	@echo "$(GREEN)Cleanup complete!$(NC)"

backup-config: ## Backup local configuration files
	@echo "$(YELLOW)Creating backup of configuration...$(NC)"
	@mkdir -p backups
	@tar czf backups/config-backup-$$(date +%Y%m%d-%H%M%S).tar.gz \
		group_vars/ inventory.yml ansible.cfg 2>/dev/null || true
	@echo "$(GREEN)Backup created in backups/$(NC)"

list-roles: ## List all available roles
	@echo "$(BLUE)Available Roles:$(NC)"
	@ls -1 roles/ | while read role; do \
		if [ -d "roles/$$role/tasks" ]; then \
			echo "  $(GREEN)$$role$(NC)"; \
		fi \
	done

ssh: ## SSH to the mail server
	@SERVER_IP=$$(grep mail_server_ip group_vars/all/vars.yml | awk '{print $$2}' | tr -d '"'); \
	SERVER_USER=$$(grep mail_server_user group_vars/all/vars.yml | awk '{print $$2}' | tr -d '"' || echo "root"); \
	echo "$(YELLOW)Connecting to $$SERVER_USER@$$SERVER_IP...$(NC)"; \
	ssh $$SERVER_USER@$$SERVER_IP

.DEFAULT_GOAL := help

