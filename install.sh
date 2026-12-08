#!/bin/bash

# ==========================================
# Colors
# ==========================================
GREEN="\033[1;32m"
RED="\033[1;31m"
YELLOW="\033[1;33m"
CYAN="\033[1;36m"
NC="\033[0m"

# ==========================================
# Variables
# ==========================================
VERSION="3.5.0"
WORK_DIR="/root/client_bot"
SERVICE_NAME="client_bot"
FILE_NAME="client_bot.bin"

# لینک دانلود مستقیم آخرین نسخه از بخش Releases گیتهاب
DOWNLOAD_URL="https://github.com/Mamadhp-eng/PanelSaz/releases/latest/download/$FILE_NAME"

# ==========================================
# Check Root
# ==========================================
if [ "$EUID" -ne 0 ]; then
  echo -e "${RED}❌ Error: Please run this script as root (sudo -i)${NC}"
  exit 1
fi

# ==========================================
# Header
# ==========================================
function print_header() {
    clear
    echo -e "${CYAN}=================================================${NC}"
    echo -e "${GREEN}      🚀 PanelSaz Client Bot Installer 🚀      ${NC}"
    echo -e "${YELLOW}               Version: ${VERSION}               ${NC}"
    echo -e "${CYAN}=================================================${NC}"
    echo -e " 👨‍💻 Creator: Muhammad Hoseinpour"
    echo -e " ✈️ Telegram: t.me/muhammad_hoseinpour"
    echo -e " 🔗 GitHub: github.com/Mamadhp-eng/PanelSaz"
    echo -e "${CYAN}=================================================${NC}"
}

# ==========================================
# Helper: Stop All Bot Processes & Clean Nuitka Cache
# ==========================================
function force_stop_bot_processes() {
    systemctl stop ${SERVICE_NAME} 2>/dev/null
    pkill -9 -f "${WORK_DIR}/${FILE_NAME}" 2>/dev/null
    pkill -9 -f "${FILE_NAME}" 2>/dev/null
    pkill -9 -f "/tmp/onefile_" 2>/dev/null
    pkill -9 -f "${WORK_DIR}/bot.py" 2>/dev/null
    rm -rf /tmp/onefile_* 2>/dev/null
    sleep 1
}

# ==========================================
# Helper: Write/Update Systemd Service File
# ==========================================
function write_systemd_service() {
    cat <<EOF > /etc/systemd/system/${SERVICE_NAME}.service
[Unit]
Description=PanelSaz Client Bot
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=${WORK_DIR}
ExecStart=${WORK_DIR}/${FILE_NAME}
KillMode=control-group
KillSignal=SIGKILL
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable ${SERVICE_NAME} >/dev/null 2>&1
}

# ==========================================
# Helper: Download Binary with Cache-Busting & Size Check
# ==========================================
function download_latest_binary() {
    local TMP_FILE="${WORK_DIR}/${FILE_NAME}.download"
    rm -f "$TMP_FILE"

    echo -e "${YELLOW}Downloading latest binary from GitHub Releases (Cache-Busted)...${NC}"
    curl -fL \
      -H "Cache-Control: no-cache, no-store, must-revalidate" \
      -H "Pragma: no-cache" \
      "${DOWNLOAD_URL}?t=$(date +%s)" \
      -o "$TMP_FILE"

    if [ ! -f "$TMP_FILE" ]; then
        echo -e "${RED}❌ Download failed! Please check your internet or GitHub Releases.${NC}"
        return 1
    fi

    local FILE_SIZE
    FILE_SIZE=$(stat -c%s "$TMP_FILE" 2>/dev/null || wc -c < "$TMP_FILE")
    if [ "$FILE_SIZE" -lt 1000000 ]; then
        echo -e "${RED}❌ Downloaded file is too small (${FILE_SIZE} bytes)! Check GitHub Release asset link.${NC}"
        rm -f "$TMP_FILE"
        return 1
    fi

    mv -f "$TMP_FILE" "${WORK_DIR}/${FILE_NAME}"
    chmod +x "${WORK_DIR}/${FILE_NAME}"

    local FILE_HASH
    FILE_HASH=$(sha256sum "${WORK_DIR}/${FILE_NAME}" | awk '{print substr($1,1,12)}')
    echo -e "${GREEN}✔️ Binary verified! Size: $((FILE_SIZE / 1024 / 1024)) MB | SHA256: ${FILE_HASH}${NC}"
    return 0
}

# ==========================================
# Main Menu
# ==========================================
function show_menu() {
    print_header
    echo -e "  [1] 📥 Install New Bot"
    echo -e "  [2] 🔄 Update Bot (Latest Version)"
    echo -e "  [3] ⏹️ Stop Bot Service"
    echo -e "  [4] ▶️ Restart Bot Service"
    echo -e "  [5] 🗑 Uninstall Bot Service"
    echo -e "  [0] ❌ Exit"
    echo -e "${CYAN}=================================================${NC}"
    read -p "Please select an option [0-5]: " choice

    case $choice in
        1) install_bot ;;
        2) update_bot ;;
        3) stop_bot ;;
        4) restart_bot ;;
        5) uninstall_bot ;;
        0) echo -e "${GREEN}Exiting installer. Goodbye!${NC}"; exit 0 ;;
        *) echo -e "${RED}Invalid option! Please try again.${NC}"; sleep 2; show_menu ;;
    esac
}

function install_bot() {
    print_header
    echo -e "${CYAN}--- Installing Client Bot ---${NC}"
    
    while true; do
        read -p "👉 Enter your Bot Token (e.g., 123456:ABC-DEF): " BOT_TOKEN
        if [[ "$BOT_TOKEN" =~ ^[0-9]+:[a-zA-Z0-9_-]+$ ]]; then
            break
        else
            echo -e "${RED}❌ Invalid token format! Please enter a valid Telegram Bot Token.${NC}"
        fi
    done

    while true; do
        read -p "👉 Enter your numeric Telegram User ID (e.g., 123456789): " ADMIN_ID
        if [[ "$ADMIN_ID" =~ ^[0-9]+$ ]]; then
            break
        else
            echo -e "${RED}❌ Invalid ID format! Please enter numbers only.${NC}"
        fi
    done

    force_stop_bot_processes
    mkdir -p "$WORK_DIR"
    cd "$WORK_DIR" || exit 1
    
    echo -e "${YELLOW}Installing basic system utilities...${NC}"
    apt update -y
    apt install curl wget unzip sqlite3 psmisc -y
    
    if ! download_latest_binary; then
        exit 1
    fi

    echo -e "${YELLOW}Generating Initial Config...${NC}"
    cat <<EOF > config.json
{
    "bot_token": "$BOT_TOKEN",
    "super_admin": $ADMIN_ID,
    "panel_url": "",
    "panel_login_url": "",
    "marzban_admin_username": "",
    "marzban_admin_password": "",
    "card_number": "",
    "card_holder": "",
    "auto_backup_hours": 0,
    "test_is_active": true,
    "test_volume_mb": 1024,
    "test_days": 1,
    "test_limit_per_user": 1,
    "test_group_id": "2",
    "min_deposit": 50000,
    "payg_price_per_gb": 3000,
    "fixed_price_per_gb": 3000,
    "payg_limit_per_user": 1,
    "low_balance_threshold": 100000,
    "faq_text": "",
    "force_channel": "",
    "license_key": "",
    "auto_card_port": 8082,
    "btn_buy_panel": "🛒 خرید پنل نمایندگی 🛒",
    "btn_wallet": "👤 کیف پول",
    "btn_my_services": "🌐 سرویس‌های من",
    "btn_test_config": "🎁 دریافت کانفیگ تست",
    "btn_faq": "❓ سوالات متداول",
    "btn_support": "🎧 ارتباط با پشتیبانی",
    "btn_payg": "⚖️ پرداخت در ازای مصرف",
    "btn_fixed_plans": "📦 پنل‌های ثابت",
    "welcome_message": "👋 به ربات پاسارگاد خوش آمدید."
}
EOF

    echo -e "${YELLOW}Creating background service (Systemd)...${NC}"
    write_systemd_service
    systemctl start ${SERVICE_NAME}
    
    echo -e "${GREEN}✅ Installation completed successfully!${NC}"
    echo -e "Go to your bot in Telegram and send /start"
    echo ""
    read -p "Press Enter to return to the main menu..."
    show_menu
}

function update_bot() {
    print_header
    echo -e "${RED}=================================================${NC}"
    echo -e "${YELLOW}              ⚠️ CRITICAL WARNING ⚠️             ${NC}"
    echo -e "${CYAN}Please BACKUP your database from the bot menu before updating!${NC}"
    echo -e "${RED}=================================================${NC}"
    
    read -p "Have you backed up your data? Proceed with update? (y/n): " confirm
    if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
        echo -e "${YELLOW}Update canceled.${NC}"; sleep 2; show_menu; return
    fi

    echo -e "${CYAN}--- Updating Client Bot ---${NC}"
    if [ -d "$WORK_DIR" ]; then
        cd "$WORK_DIR" || exit 1

        echo -e "${YELLOW}Stopping bot service & cleaning old processes...${NC}"
        force_stop_bot_processes

        if ! download_latest_binary; then
            echo -e "${RED}❌ Update aborted because download failed. Starting previous binary...${NC}"
            systemctl start ${SERVICE_NAME} 2>/dev/null
            read -p "Press Enter to return to the main menu..."
            show_menu
            return
        fi

        # حذف فایل‌های سورس قدیمی در صورت وجود از نسخه‌های قبل
        rm -f "${WORK_DIR}/bot.py" "${WORK_DIR}/client_bot.py" 2>/dev/null

        echo -e "${YELLOW}Updating systemd service definition & restarting bot...${NC}"
        write_systemd_service
        systemctl restart ${SERVICE_NAME}
        
        echo -e "${GREEN}✅ Bot updated and restarted successfully!${NC}"
        echo -e "${CYAN}💡 Send /start in Telegram to refresh your bot menu.${NC}"
    else
        echo -e "${RED}❌ Bot is not installed in ${WORK_DIR}!${NC}"
    fi
    echo ""; read -p "Press Enter to return to the main menu..."
    show_menu
}

function stop_bot() {
    echo -e "${CYAN}--- Stopping Client Bot ---${NC}"
    force_stop_bot_processes
    echo -e "${GREEN}✅ Bot stopped.${NC}"
    echo ""; read -p "Press Enter to return..."
    show_menu
}

function restart_bot() {
    echo -e "${CYAN}--- Restarting Client Bot ---${NC}"
    force_stop_bot_processes
    systemctl start ${SERVICE_NAME} 2>/dev/null
    echo -e "${GREEN}✅ Bot restarted.${NC}"
    echo ""; read -p "Press Enter to return..."
    show_menu
}

function uninstall_bot() {
    print_header
    echo -e "${RED}⚠️ Are you sure you want to UNINSTALL the bot files? (y/n): ${NC}"
    read confirm
    if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then
        echo -e "${YELLOW}Removing service and files...${NC}"
        force_stop_bot_processes
        systemctl disable ${SERVICE_NAME} 2>/dev/null
        rm -f /etc/systemd/system/${SERVICE_NAME}.service
        systemctl daemon-reload
        rm -rf "$WORK_DIR"
        echo -e "${GREEN}✅ Bot and all its files have been permanently deleted.${NC}"
    else
        echo -e "${GREEN}Operation canceled.${NC}"
    fi
    echo ""; read -p "Press Enter to return..."
    show_menu
}

# Execute
show_menu
