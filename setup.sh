#!/bin/bash
# Mail Server Setup Helper Script

set -e

echo "=========================================="
echo "Mail Server Setup"
echo "=========================================="
echo ""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if ansible is installed
if ! command -v ansible &> /dev/null; then
    echo -e "${RED}Error: Ansible is not installed${NC}"
    echo "Install it with: brew install ansible (macOS) or apt install ansible (Linux)"
    exit 1
fi

echo -e "${GREEN}✓ Ansible is installed${NC}"

# Install required collections
echo ""
echo "Installing required Ansible collections..."
ansible-galaxy collection install -r requirements.yml

echo ""
echo -e "${GREEN}✓ Collections installed${NC}"

# Check if vault file exists
if [ ! -f "group_vars/all/vault.yml" ]; then
    echo ""
    echo -e "${YELLOW}Vault file not found. Creating from template...${NC}"
    cp group_vars/all/vault.yml.example group_vars/all/vault.yml
    
    echo ""
    echo -e "${YELLOW}Please edit group_vars/all/vault.yml and set secure passwords${NC}"
    echo "Press Enter when done..."
    read
fi

# Check if vault is encrypted
if head -1 group_vars/all/vault.yml | grep -q "ANSIBLE_VAULT"; then
    echo -e "${GREEN}✓ Vault is encrypted${NC}"
else
    echo ""
    echo -e "${YELLOW}Encrypting vault file...${NC}"
    ansible-vault encrypt group_vars/all/vault.yml
    echo -e "${GREEN}✓ Vault encrypted${NC}"
fi

# Check if config file exists
if [ ! -f "group_vars/all/config.yml" ]; then
    echo ""
    echo -e "${YELLOW}Config file not found. Creating from template...${NC}"
    cp group_vars/all/config.yml.example group_vars/all/config.yml
    echo ""
    echo -e "${YELLOW}Please edit group_vars/all/config.yml with your domain settings${NC}"
    echo "Press Enter when done..."
    read
fi

# Check if vars are configured
if grep -q "YOUR_SERVER_IP" group_vars/all/vars.yml; then
    echo ""
    echo -e "${RED}Error: Please configure group_vars/all/vars.yml first${NC}"
    echo "Update the following values:"
    echo "  - mail_server_ip"
    echo "  - mail_server_ipv4"
    echo "  - mail_server_ipv6 (if using IPv6)"
    echo ""
    echo "Press Enter when done..."
    read
fi

# Test connection
echo ""
echo "Testing connection to mail server..."
if ansible -i inventory.yml mailservers -m ping --ask-vault-pass; then
    echo -e "${GREEN}✓ Connection successful${NC}"
else
    echo -e "${RED}✗ Connection failed${NC}"
    echo "Please check:"
    echo "  1. Server IP is correct in group_vars/all/vars.yml"
    echo "  2. SSH key is configured"
    echo "  3. Server is accessible"
    exit 1
fi

# Ask to run playbook
echo ""
echo -e "${YELLOW}Ready to run the playbook!${NC}"
echo ""
echo "This will:"
echo "  - Install and configure all mail services"
echo "  - Request Let's Encrypt certificates"
echo "  - Create email accounts"
echo "  - Configure spam filtering"
echo "  - Set up firewall rules"
echo ""
echo "Installation will take 15-30 minutes."
echo ""
read -p "Do you want to proceed? (yes/no): " answer

if [ "$answer" = "yes" ]; then
    echo ""
    echo "Running playbook..."
    ansible-playbook -i inventory.yml playbook.yml --ask-vault-pass
    
    echo ""
    echo -e "${GREEN}=========================================="
    echo "Installation Complete!"
    echo "==========================================${NC}"
    echo ""
    echo "Next steps:"
    echo "1. Configure DNS records (see output above)"
    echo "2. Wait 5-10 minutes for DNS propagation"
    echo "3. Test your mail server at https://www.mail-tester.com/"
    echo "4. Configure your email client"
    echo ""
    echo "For detailed instructions, see:"
    echo "  - README.md - Installation, management, troubleshooting"
    echo "  - CHEATSHEET.md - Copy/paste-friendly commands"
    echo ""
    echo "Web interfaces:"
    echo "  - Rspamd: Check your configured rspamd domain in config.yml"
    echo ""
else
    echo "Setup cancelled. Run this script again when ready."
    exit 0
fi

