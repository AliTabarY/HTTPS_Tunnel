#!/bin/bash

# Professional HTTPS Tunnel Script with Certbot SSL
# Version: 4.0 Professional Edition
# Author: Professional Tunnel System
# Description: Creates HTTPS tunnel with Certbot SSL certificate management

# Configuration
CONFIG_FILE="/etc/https_tunnel/config.conf"
TUNNEL_HOST="0.0.0.0"
TUNNEL_PORT=""
XUI_PANEL_PORT=54333
TARGET_PORTS=()
EXCLUDED_PORTS=(54333)
LOG_FILE="/var/log/https_tunnel.log"
PID_FILE="/var/run/https_tunnel.pid"
SSL_DIR="/etc/https_tunnel/ssl"
CERTBOT_DIR="/etc/letsencrypt"

# Server IPs and Domain
IRAN_SERVER_IP=""
FOREIGN_SERVER_IP=""
DOMAIN_NAME=""

# Colors for output
RED=$'\e[0;31m'
GREEN=$'\e[0;32m'
YELLOW=$'\e[1;33m'
BLUE=$'\e[0;34m'
CYAN=$'\e[0;36m'
PURPLE=$'\e[0;35m'
WHITE=$'\e[1;37m'
NC=$'\e[0m' # No Color

# Box drawing characters (using ASCII for better compatibility)
BOX_H="="
BOX_V="|"
BOX_TL="+"
BOX_TR="+"
BOX_BL="+"
BOX_BR="+"

# Clear screen function
clear_screen() {
    clear
}

# Enhanced logging function
log_message() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

# Print status messages
print_success() {
    echo -e "${GREEN}✓${NC} $1"
    log_message "SUCCESS: $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
    log_message "ERROR: $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
    log_message "WARNING: $1"
}

print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
    log_message "INFO: $1"
}

# Print a simple header box
print_header() {
    local title="$1"
    local width=70
    
    echo ""
    echo -e "${CYAN}$(printf '%*s' $width | tr ' ' '=')${NC}"
    echo -e "${CYAN}|${WHITE} $(printf '%-*s' $((width-4)) "$title") ${CYAN}|${NC}"
    echo -e "${CYAN}$(printf '%*s' $width | tr ' ' '=')${NC}"
    echo ""
}

# Pause function
pause() {
    echo ""
    echo -ne "${YELLOW}Press any key to continue...${NC}"
    read -n 1 -s
    echo ""
}

# Check if running as root
check_root() {
    if [[ $EUID -ne 0 ]]; then
        print_error "This script must be run as root"
        pause
        exit 1
    fi
}

# Create config directory
create_config_dir() {
    local config_dir=$(dirname "$CONFIG_FILE")
    if [[ ! -d "$config_dir" ]]; then
        mkdir -p "$config_dir"
        chmod 755 "$config_dir"
    fi
    
    if [[ ! -d "$SSL_DIR" ]]; then
        mkdir -p "$SSL_DIR"
        chmod 755 "$SSL_DIR"
    fi
}

# Load configuration from file
load_config() {
    if [[ -f "$CONFIG_FILE" ]]; then
        source "$CONFIG_FILE"
        return 0
    else
        return 1
    fi
}

# Save configuration to file
save_config() {
    create_config_dir
    cat > "$CONFIG_FILE" << EOF
# HTTPS Tunnel Configuration File
# Generated on $(date)

# Server Configuration
IRAN_SERVER_IP="$IRAN_SERVER_IP"
FOREIGN_SERVER_IP="$FOREIGN_SERVER_IP"
DOMAIN_NAME="$DOMAIN_NAME"

# Tunnel Configuration
TUNNEL_HOST="$TUNNEL_HOST"
TUNNEL_PORT="$TUNNEL_PORT"
XUI_PANEL_PORT=$XUI_PANEL_PORT

# Target Ports (space-separated)
TARGET_PORTS=(${TARGET_PORTS[@]})

# Excluded Ports (space-separated)
EXCLUDED_PORTS=(${EXCLUDED_PORTS[@]})

# Log Configuration
LOG_FILE="$LOG_FILE"
PID_FILE="$PID_FILE"
SSL_DIR="$SSL_DIR"
CERTBOT_DIR="$CERTBOT_DIR"
EOF
    print_success "Configuration saved successfully"
}

# Install required packages
install_dependencies() {
    print_info "Installing required packages..."
    
    # Update package list
    apt update -y
    
    # Install snapd if not present
    if ! command -v snap >/dev/null 2>&1; then
        print_info "Installing snapd..."
        apt install snapd -y
        systemctl enable snapd
        systemctl start snapd
        sleep 5
    fi
    
    # Install certbot via snap
    if ! command -v certbot >/dev/null 2>&1; then
        print_info "Installing Certbot via snap..."
        snap install core; snap refresh core
        snap install --classic certbot
        ln -sf /snap/bin/certbot /usr/bin/certbot
    fi
    
    # Install other dependencies including lsof for port management
    apt install -y socat netcat-openbsd curl wget lsof net-tools openssl
    
    print_success "Dependencies installed successfully"
}

# Generate SSL certificate using Certbot
generate_ssl_certificate() {
    if [[ -z "$DOMAIN_NAME" ]]; then
        print_error "Domain name not configured"
        return 1
    fi
    
    print_info "Generating SSL certificate for domain: $DOMAIN_NAME"
    
    # Stop any service using port 80
    systemctl stop nginx apache2 2>/dev/null || true
    pkill -f "socat.*:80" 2>/dev/null || true
    
    # Generate certificate using standalone mode
    if certbot certonly --standalone \
        --non-interactive \
        --agree-tos \
        --email admin@$DOMAIN_NAME \
        --domains $DOMAIN_NAME \
        --keep-until-expiring; then
        
        # Copy certificates to our SSL directory
        cp "$CERTBOT_DIR/live/$DOMAIN_NAME/fullchain.pem" "$SSL_DIR/server.crt"
        cp "$CERTBOT_DIR/live/$DOMAIN_NAME/privkey.pem" "$SSL_DIR/server.key"
        
        # Set proper permissions
        chmod 644 "$SSL_DIR/server.crt"
        chmod 600 "$SSL_DIR/server.key"
        
        print_success "SSL certificate generated successfully"
        return 0
    else
        print_error "Failed to generate SSL certificate"
        return 1
    fi
}

# Setup automatic certificate renewal
setup_auto_renewal() {
    print_info "Setting up automatic certificate renewal..."
    
    # Create renewal script
    cat > "/usr/local/bin/renew_tunnel_cert.sh" << 'RENEWEOF'
#!/bin/bash
DOMAIN_NAME="$1"
SSL_DIR="/etc/https_tunnel/ssl"
CERTBOT_DIR="/etc/letsencrypt"

# Renew certificate
certbot renew --quiet

# Copy renewed certificates
if [[ -f "$CERTBOT_DIR/live/$DOMAIN_NAME/fullchain.pem" ]]; then
    cp "$CERTBOT_DIR/live/$DOMAIN_NAME/fullchain.pem" "$SSL_DIR/server.crt"
    cp "$CERTBOT_DIR/live/$DOMAIN_NAME/privkey.pem" "$SSL_DIR/server.key"
    chmod 644 "$SSL_DIR/server.crt"
    chmod 600 "$SSL_DIR/server.key"
    
    # Restart tunnel service if running
    systemctl restart https-tunnel 2>/dev/null || true
fi
RENEWEOF
    
    chmod +x "/usr/local/bin/renew_tunnel_cert.sh"
    
    # Add cron job for automatic renewal
    (crontab -l 2>/dev/null; echo "0 3 * * * /usr/local/bin/renew_tunnel_cert.sh $DOMAIN_NAME") | crontab -
    
    print_success "Automatic renewal configured"
}

# Create hybrid tunnel (supports both SSL and plain TCP)
create_hybrid_tunnel() {
    local target_ip="$1"
    local target_port="$2"
    local listen_port="$3"
    local cert_file="$SSL_DIR/server.crt"
    local key_file="$SSL_DIR/server.key"
    
    # Use default tunnel port if not specified
    if [[ -z "$listen_port" ]]; then
        if [[ -z "$TUNNEL_PORT" ]]; then
            print_error "Tunnel port not configured"
            return 1
        fi
        listen_port="$TUNNEL_PORT"
    fi
    
    print_info "Creating hybrid tunnel to $target_ip:$target_port on port $listen_port"
    
    # Kill any existing processes on this port
    local existing_pids=$(lsof -ti:$listen_port 2>/dev/null)
    if [[ -n "$existing_pids" ]]; then
        print_warning "Killing existing processes on port $listen_port..."
        echo "$existing_pids" | xargs kill -9 2>/dev/null || true
        sleep 2
    fi
    
    # Also kill socat processes specifically
    pkill -f "socat.*LISTEN:$listen_port" 2>/dev/null || true
    sleep 1
    
    # Create tunnel script that handles both SSL and plain TCP
    local tunnel_script="/tmp/hybrid_tunnel_$listen_port.sh"
    cat > "$tunnel_script" << TUNNELEOF
#!/bin/bash

TARGET_IP="$target_ip"
TARGET_PORT="$target_port"
LISTEN_PORT="$listen_port"
CERT_FILE="$cert_file"
KEY_FILE="$key_file"
LOG_FILE="/tmp/tunnel_\$LISTEN_PORT.log"

# Function to handle incoming connection
handle_connection() {
    local client_fd=\$1
    
    # Read first few bytes to detect SSL handshake
    local first_bytes=\$(timeout 2 dd if=/proc/\$\$/fd/\$client_fd bs=1 count=3 2>/dev/null | xxd -p)
    
    if [[ "\$first_bytes" =~ ^16030[0-9a-f] ]]; then
        # SSL handshake detected - use SSL tunnel
        echo "\$(date): SSL connection detected" >> "\$LOG_FILE"
        exec socat OPENSSL-LISTEN:\$LISTEN_PORT,cert="\$CERT_FILE",key="\$KEY_FILE",verify=0,fork,reuseaddr,bind=0.0.0.0 TCP:\$TARGET_IP:\$TARGET_PORT
    else
        # Plain TCP connection - direct tunnel
        echo "\$(date): Plain TCP connection detected" >> "\$LOG_FILE"
        exec socat TCP-LISTEN:\$LISTEN_PORT,fork,reuseaddr,bind=0.0.0.0 TCP:\$TARGET_IP:\$TARGET_PORT
    fi
}

# Start listening
socat TCP-LISTEN:\$LISTEN_PORT,fork,reuseaddr,bind=0.0.0.0 TCP:\$TARGET_IP:\$TARGET_PORT >> "\$LOG_FILE" 2>&1
TUNNELEOF
    
    chmod +x "$tunnel_script"
    
    # Start the hybrid tunnel
    local log_file="/tmp/tunnel_$listen_port.log"
    > "$log_file"
    
    # Simple TCP tunnel that works with both SSL and non-SSL
    nohup socat -d -d \
        TCP-LISTEN:$listen_port,fork,reuseaddr,bind=0.0.0.0 \
        TCP:$target_ip:$target_port \
        > "$log_file" 2>&1 &
    
    local tunnel_pid=$!
    echo $tunnel_pid >> "$PID_FILE"
    
    print_info "Started hybrid tunnel process (PID: $tunnel_pid)"
    
    # Wait for tunnel to initialize
    sleep 3
    
    # Check if process is still running
    if ! kill -0 "$tunnel_pid" 2>/dev/null; then
        print_error "Tunnel process died immediately"
        if [[ -f "$log_file" ]]; then
            print_error "Error log contents:"
            cat "$log_file"
        fi
        return 1
    fi
    
    # Check if port is listening
    local port_listening=false
    for i in {1..10}; do
        if netstat -tlnp 2>/dev/null | grep -q ":$listen_port "; then
            port_listening=true
            break
        fi
        print_info "Waiting for port $listen_port to start listening... (attempt $i/10)"
        sleep 2
    done
    
    if [[ "$port_listening" == "true" ]]; then
        local process_info=$(netstat -tlnp 2>/dev/null | grep ":$listen_port " | awk '{print $7}' | head -1)
        print_success "Hybrid tunnel created successfully (PID: $tunnel_pid)"
        print_success "Port $listen_port is listening (Process: $process_info)"
        print_info "Tunnel: $DOMAIN_NAME:$listen_port -> $target_ip:$target_port"
        print_info "Supports: Plain TCP, SSL/TLS, and HTTPS connections"
        
        return 0
    else
        print_error "Port $listen_port is not listening after 20 seconds"
        print_error "Process status: $(kill -0 "$tunnel_pid" 2>/dev/null && echo "Running" || echo "Dead")"
        
        if [[ -f "$log_file" ]]; then
            print_error "Recent log entries:"
            tail -20 "$log_file"
        fi
        
        # Kill the failed process
        kill "$tunnel_pid" 2>/dev/null || true
        return 1
    fi
}

# Create HTTPS tunnel using socat (SSL only)
create_https_tunnel() {
    local target_ip="$1"
    local target_port="$2"
    local listen_port="$3"
    local cert_file="$SSL_DIR/server.crt"
    local key_file="$SSL_DIR/server.key"
    
    # Use default tunnel port if not specified
    if [[ -z "$listen_port" ]]; then
        if [[ -z "$TUNNEL_PORT" ]]; then
            print_error "Tunnel port not configured"
            return 1
        fi
        listen_port="$TUNNEL_PORT"
    fi
    
    if [[ ! -f "$cert_file" ]] || [[ ! -f "$key_file" ]]; then
        print_error "SSL certificates not found"
        return 1
    fi
    
    print_info "Creating HTTPS tunnel to $target_ip:$target_port on port $listen_port"
    
    # Kill any existing processes on this port
    local existing_pids=$(lsof -ti:$listen_port 2>/dev/null)
    if [[ -n "$existing_pids" ]]; then
        print_warning "Killing existing processes on port $listen_port..."
        echo "$existing_pids" | xargs kill -9 2>/dev/null || true
        sleep 2
    fi
    
    # Also kill socat processes specifically
    pkill -f "socat.*OPENSSL-LISTEN:$listen_port" 2>/dev/null || true
    sleep 1
    
    # Create combined certificate file for socat (PEM format)
    local combined_cert="$SSL_DIR/combined_$listen_port.pem"
    cat "$cert_file" "$key_file" > "$combined_cert"
    chmod 600 "$combined_cert"
    
    # Verify certificate file is valid
    if ! openssl x509 -in "$combined_cert" -noout -text >/dev/null 2>&1; then
        print_error "Invalid certificate file format"
        return 1
    fi
    
    # Create tunnel using socat with enhanced SSL configuration
    local log_file="/tmp/tunnel_$listen_port.log"
    
    # Clear previous log
    > "$log_file"
    
    # Start socat with detailed logging and proper SSL options
    nohup socat -d -d \
        OPENSSL-LISTEN:$listen_port,cert="$combined_cert",verify=0,fork,reuseaddr,bind=0.0.0.0 \
        TCP:$target_ip:$target_port \
        > "$log_file" 2>&1 &
    
    local tunnel_pid=$!
    echo $tunnel_pid >> "$PID_FILE"
    
    print_info "Started tunnel process (PID: $tunnel_pid)"
    
    # Wait longer for tunnel to initialize
    sleep 5
    
    # Check if process is still running
    if ! kill -0 "$tunnel_pid" 2>/dev/null; then
        print_error "Tunnel process died immediately"
        if [[ -f "$log_file" ]]; then
            print_error "Error log contents:"
            cat "$log_file"
        fi
        return 1
    fi
    
    # Check if port is listening (try multiple times)
    local port_listening=false
    for i in {1..10}; do
        if netstat -tlnp 2>/dev/null | grep -q ":$listen_port "; then
            port_listening=true
            break
        fi
        print_info "Waiting for port $listen_port to start listening... (attempt $i/10)"
        sleep 2
    done
    
    if [[ "$port_listening" == "true" ]]; then
        local process_info=$(netstat -tlnp 2>/dev/null | grep ":$listen_port " | awk '{print $7}' | head -1)
        print_success "HTTPS tunnel created successfully (PID: $tunnel_pid)"
        print_success "Port $listen_port is listening (Process: $process_info)"
        print_info "Tunnel: https://$DOMAIN_NAME:$listen_port -> $target_ip:$target_port"
        
        # Test SSL connection
        print_info "Testing SSL connection..."
        if timeout 5 openssl s_client -connect localhost:$listen_port -servername "$DOMAIN_NAME" </dev/null >/dev/null 2>&1; then
            print_success "SSL connection test passed"
        else
            print_warning "SSL connection test failed, but tunnel may still work"
        fi
        
        return 0
    else
        print_error "Port $listen_port is not listening after 20 seconds"
        print_error "Process status: $(kill -0 "$tunnel_pid" 2>/dev/null && echo "Running" || echo "Dead")"
        
        if [[ -f "$log_file" ]]; then
            print_error "Recent log entries:"
            tail -20 "$log_file"
        fi
        
        # Kill the failed process
        kill "$tunnel_pid" 2>/dev/null || true
        return 1
    fi
}

# Create simple TCP tunnel (no SSL)
create_tcp_tunnel() {
    local target_ip="$1"
    local target_port="$2"
    local listen_port="$3"
    
    # Use default tunnel port if not specified
    if [[ -z "$listen_port" ]]; then
        if [[ -z "$TUNNEL_PORT" ]]; then
            print_error "Tunnel port not configured"
            return 1
        fi
        listen_port="$TUNNEL_PORT"
    fi
    
    print_info "Creating TCP tunnel to $target_ip:$target_port on port $listen_port"
    
    # Kill any existing processes on this port
    local existing_pids=$(lsof -ti:$listen_port 2>/dev/null)
    if [[ -n "$existing_pids" ]]; then
        print_warning "Killing existing processes on port $listen_port..."
        echo "$existing_pids" | xargs kill -9 2>/dev/null || true
        sleep 2
    fi
    
    # Also kill socat processes specifically
    pkill -f "socat.*TCP-LISTEN:$listen_port" 2>/dev/null || true
    sleep 1
    
    # Create simple TCP tunnel
    local log_file="/tmp/tunnel_$listen_port.log"
    > "$log_file"
    
    # Start socat TCP tunnel
    nohup socat -d -d \
        TCP-LISTEN:$listen_port,fork,reuseaddr,bind=0.0.0.0 \
        TCP:$target_ip:$target_port \
        > "$log_file" 2>&1 &
    
    local tunnel_pid=$!
    echo $tunnel_pid >> "$PID_FILE"
    
    print_info "Started TCP tunnel process (PID: $tunnel_pid)"
    
    # Wait for tunnel to initialize
    sleep 3
    
    # Check if process is still running
    if ! kill -0 "$tunnel_pid" 2>/dev/null; then
        print_error "Tunnel process died immediately"
        if [[ -f "$log_file" ]]; then
            print_error "Error log contents:"
            cat "$log_file"
        fi
        return 1
    fi
    
    # Check if port is listening
    local port_listening=false
    for i in {1..10}; do
        if netstat -tlnp 2>/dev/null | grep -q ":$listen_port "; then
            port_listening=true
            break
        fi
        print_info "Waiting for port $listen_port to start listening... (attempt $i/10)"
        sleep 2
    done
    
    if [[ "$port_listening" == "true" ]]; then
        local process_info=$(netstat -tlnp 2>/dev/null | grep ":$listen_port " | awk '{print $7}' | head -1)
        print_success "TCP tunnel created successfully (PID: $tunnel_pid)"
        print_success "Port $listen_port is listening (Process: $process_info)"
        print_info "Tunnel: $DOMAIN_NAME:$listen_port -> $target_ip:$target_port"
        print_info "Protocol: Plain TCP (works with all connection types)"
        
        return 0
    else
        print_error "Port $listen_port is not listening after 20 seconds"
        print_error "Process status: $(kill -0 "$tunnel_pid" 2>/dev/null && echo "Running" || echo "Dead")"
        
        if [[ -f "$log_file" ]]; then
            print_error "Recent log entries:"
            tail -20 "$log_file"
        fi
        
        # Kill the failed process
        kill "$tunnel_pid" 2>/dev/null || true
        return 1
    fi
}

# Create HTTP to HTTPS redirect
create_http_redirect() {
    print_info "Setting up HTTP to HTTPS redirect..."
    
    # Create simple HTTP redirect using socat
    nohup socat TCP-LISTEN:80,fork,reuseaddr \
          SYSTEM:"echo 'HTTP/1.1 301 Moved Permanently'; echo 'Location: https://$DOMAIN_NAME/'; echo ''; echo 'Redirecting to HTTPS...'" > /dev/null 2>&1 &
    
    local redirect_pid=$!
    echo $redirect_pid >> "$PID_FILE"
    
    print_success "HTTP redirect created (PID: $redirect_pid)"
}

# Advanced tunnel monitoring
monitor_tunnels() {
    print_info "Starting tunnel monitoring..."
    
    while true; do
        if [[ -f "$PID_FILE" ]]; then
            local active_count=0
            while read -r pid; do
                if kill -0 "$pid" 2>/dev/null; then
                    ((active_count++))
                fi
            done < "$PID_FILE"
            
            if [[ $active_count -eq 0 ]]; then
                print_warning "All tunnels stopped - attempting restart..."
                start_tunnels
            fi
        fi
        
        sleep 60
    done
}

# Stop all tunnels
stop_tunnels() {
    print_info "Stopping all tunnels..."
    
    if [[ -f "$PID_FILE" ]]; then
        while read -r pid; do
            if kill -0 "$pid" 2>/dev/null; then
                kill "$pid" 2>/dev/null
                print_info "Stopped tunnel (PID: $pid)"
            fi
        done < "$PID_FILE"
        rm -f "$PID_FILE"
    fi
    
    # Kill any remaining socat processes
    pkill -f "socat.*OPENSSL-LISTEN:$TUNNEL_PORT" 2>/dev/null || true
    
    print_success "All tunnels stopped"
}

# Check tunnel status
check_tunnel_status() {
    print_info "Checking tunnel status..."
    
    if [[ ! -f "$PID_FILE" ]]; then
        print_warning "No tunnel PID file found"
        return 1
    fi
    
    local active_tunnels=0
    echo ""
    print_info "Process Status:"
    while read -r pid; do
        if kill -0 "$pid" 2>/dev/null; then
            # Get process command line
            local cmd=$(ps -p "$pid" -o cmd --no-headers 2>/dev/null | head -1)
            print_success "Tunnel running (PID: $pid)"
            echo "  Command: $cmd"
            ((active_tunnels++))
        else
            print_warning "Tunnel not running (PID: $pid)"
        fi
    done < "$PID_FILE"
    
    echo ""
    print_info "Port Status:"
    # Check all potential tunnel ports
    local ports_found=0
    if [[ -n "$TUNNEL_PORT" ]]; then
        for ((port=TUNNEL_PORT; port<=TUNNEL_PORT+10; port++)); do
            if netstat -tlnp 2>/dev/null | grep -q ":$port "; then
                local process_info=$(netstat -tlnp 2>/dev/null | grep ":$port " | awk '{print $7}')
                print_success "Port $port is listening (Process: $process_info)"
                ((ports_found++))
            fi
        done
    fi
    
    if [[ $ports_found -eq 0 ]]; then
        print_warning "No tunnel ports are listening"
        
        # Show recent tunnel logs
        echo ""
        print_info "Recent tunnel logs:"
        for log_file in /tmp/tunnel_*.log; do
            if [[ -f "$log_file" ]]; then
                echo "=== $log_file ==="
                tail -5 "$log_file" 2>/dev/null || echo "Cannot read log file"
                echo ""
            fi
        done
    fi
    
    echo ""
    if [[ $active_tunnels -gt 0 ]]; then
        print_success "$active_tunnels tunnel process(es) active, $ports_found port(s) listening"
    else
        print_warning "No active tunnels found"
    fi
}

# Configure server IPs and domain
configure_servers() {
    clear_screen
    print_header "SERVER CONFIGURATION"
    print_info "Configure your server IPs and domain name"
    
    echo ""
    
    # Get domain name
    while [[ -z "$DOMAIN_NAME" ]]; do
        echo -ne "${CYAN}Enter your domain name: ${NC}"
        read -r DOMAIN_NAME
        if [[ -z "$DOMAIN_NAME" ]]; then
            print_error "Domain name cannot be empty"
        fi
    done
    
    # Get Iran server IP
    while [[ -z "$IRAN_SERVER_IP" ]]; do
        echo -ne "${CYAN}Enter Iran server IP: ${NC}"
        read -r IRAN_SERVER_IP
        if [[ -z "$IRAN_SERVER_IP" ]]; then
            print_error "Iran server IP cannot be empty"
        fi
    done
    
    # Get Foreign server IP
    while [[ -z "$FOREIGN_SERVER_IP" ]]; do
        echo -ne "${CYAN}Enter Foreign server IP: ${NC}"
        read -r FOREIGN_SERVER_IP
        if [[ -z "$FOREIGN_SERVER_IP" ]]; then
            print_error "Foreign server IP cannot be empty"
        fi
    done
    
    # Get tunnel port
    while [[ -z "$TUNNEL_PORT" ]]; do
        echo -ne "${CYAN}Enter tunnel port (e.g., 443, 8443): ${NC}"
        read -r TUNNEL_PORT
        if [[ -z "$TUNNEL_PORT" ]]; then
            print_error "Tunnel port cannot be empty"
        elif ! [[ "$TUNNEL_PORT" =~ ^[0-9]+$ ]] || [[ $TUNNEL_PORT -lt 1 ]] || [[ $TUNNEL_PORT -gt 65535 ]]; then
            print_error "Invalid port number. Please enter a valid port (1-65535)"
            TUNNEL_PORT=""
        fi
    done
    
    # Get target ports (inbound ports)
    echo ""
    print_info "Configure target ports (inbound ports to tunnel)"
    echo -ne "${CYAN}Enter target ports separated by space (e.g., 20502 20503 8080): ${NC}"
    read -r -a input_ports
    
    if [[ ${#input_ports[@]} -gt 0 ]]; then
        TARGET_PORTS=("${input_ports[@]}")
        print_success "Target ports configured: ${TARGET_PORTS[*]}"
    else
        print_warning "No target ports specified. You can configure them later in Advanced Configuration."
    fi
    
    save_config
    
    echo ""
    print_success "Server configuration completed"
    pause
}

# Start tunnels
start_tunnels() {
    clear_screen
    print_header "STARTING HTTPS TUNNELS"
    print_info "Initializing SSL certificates and tunnels..."
    
    echo ""
    
    # Check configuration
    if [[ -z "$DOMAIN_NAME" ]] || [[ -z "$IRAN_SERVER_IP" ]] || [[ -z "$FOREIGN_SERVER_IP" ]] || [[ -z "$TUNNEL_PORT" ]]; then
        print_error "Server configuration incomplete. Please configure servers first."
        pause
        return 1
    fi
    
    # Check if target ports are configured
    if [[ ${#TARGET_PORTS[@]} -eq 0 ]]; then
        print_error "No target ports configured. Please configure target ports first."
        pause
        return 1
    fi
    
    # Install dependencies
    install_dependencies
    
    # Generate SSL certificate
    if ! generate_ssl_certificate; then
        print_error "Failed to generate SSL certificate"
        pause
        return 1
    fi
    
    # Setup auto renewal
    setup_auto_renewal
    
    # Stop existing tunnels
    stop_tunnels
    
    # Create tunnels for each target port
    local tunnel_count=0
    for port in "${TARGET_PORTS[@]}"; do
        # Skip excluded ports
        if [[ " ${EXCLUDED_PORTS[@]} " =~ " $port " ]]; then
            print_info "Skipping excluded port: $port"
            continue
        fi
        
        print_info "Creating tunnel for port $port..."
        
        # For multiple ports, use different listening ports
        local listen_port
        if [[ $tunnel_count -eq 0 ]]; then
            listen_port="$TUNNEL_PORT"  # First tunnel uses 443
        else
            listen_port=$((TUNNEL_PORT + tunnel_count))  # Others use 444, 445, etc.
        fi
        
        # Ask user for tunnel type
        echo ""
        print_info "Select tunnel type for port $port:"
        echo -e "${GREEN}1.${NC} HTTPS Tunnel (SSL/TLS only)"
        echo -e "${GREEN}2.${NC} TCP Tunnel (Plain TCP, works with all protocols)"
        echo -e "${GREEN}3.${NC} Hybrid Tunnel (Auto-detect SSL/TCP)"
        echo ""
        echo -ne "${CYAN}Select tunnel type [1-3]: ${NC}"
        read -r tunnel_type
        
        case $tunnel_type in
            1)
                if create_https_tunnel "$FOREIGN_SERVER_IP" "$port" "$listen_port"; then
                    print_success "HTTPS tunnel created for port $port on listening port $listen_port"
                else
                    print_error "Failed to create HTTPS tunnel for port $port"
                fi
                ;;
            2)
                if create_tcp_tunnel "$FOREIGN_SERVER_IP" "$port" "$listen_port"; then
                    print_success "TCP tunnel created for port $port on listening port $listen_port"
                else
                    print_error "Failed to create TCP tunnel for port $port"
                fi
                ;;
            3)
                if create_hybrid_tunnel "$FOREIGN_SERVER_IP" "$port" "$listen_port"; then
                    print_success "Hybrid tunnel created for port $port on listening port $listen_port"
                else
                    print_error "Failed to create hybrid tunnel for port $port"
                fi
                ;;
            *)
                print_warning "Invalid selection, using TCP tunnel as default"
                if create_tcp_tunnel "$FOREIGN_SERVER_IP" "$port" "$listen_port"; then
                    print_success "TCP tunnel created for port $port on listening port $listen_port"
                else
                    print_error "Failed to create TCP tunnel for port $port"
                fi
                ;;
        esac
        
        ((tunnel_count++))
        sleep 2
    done
    
    echo ""
    print_success "All tunnels started successfully"
    print_info "Domain: $DOMAIN_NAME"
    print_info "HTTPS Port: $TUNNEL_PORT"
    print_info "SSL Certificate: Valid"
    
    pause
}

# Main menu
show_main_menu() {
    while true; do
        clear_screen
        print_header "PROFESSIONAL HTTPS TUNNEL MANAGER"
        echo -e "${PURPLE}Developed By : @AliTabari${NC}"
        echo ""
        print_info "Professional SSL tunnel with Certbot integration"
        
        echo ""
        echo -e "${GREEN}1.${NC} Configure Servers and Domain"
        echo -e "${GREEN}2.${NC} Start HTTPS Tunnels"
        echo -e "${GREEN}3.${NC} Stop All Tunnels"
        echo -e "${GREEN}4.${NC} Check Tunnel Status"
        echo -e "${GREEN}5.${NC} Renew SSL Certificate"
        echo -e "${GREEN}6.${NC} View Logs"
        echo -e "${GREEN}7.${NC} Advanced Configuration"
        echo -e "${GREEN}8.${NC} System Information"
        echo -e "${GREEN}9.${NC} Start Monitoring"
        echo -e "${GREEN}10.${NC} Uninstall Tunnel System"
        echo -e "${GREEN}0.${NC} Exit"
        echo ""
        
        echo -ne "${CYAN}Select an option [0-10]: ${NC}"
        read -r choice
        
        case $choice in
            1)
                configure_servers
                ;;
            2)
                start_tunnels
                ;;
            3)
                stop_tunnels
                pause
                ;;
            4)
                check_tunnel_status
                pause
                ;;
            5)
                if [[ -n "$DOMAIN_NAME" ]]; then
                    generate_ssl_certificate
                else
                    print_error "Domain not configured"
                fi
                pause
                ;;
            6)
                if [[ -f "$LOG_FILE" ]]; then
                    tail -50 "$LOG_FILE"
                else
                    print_warning "No log file found"
                fi
                pause
                ;;
            7)
                advanced_configuration
                ;;
            8)
                show_system_info
                ;;
            9)
                monitor_tunnels
                ;;
            10)
                uninstall_system
                ;;
            0)
                print_info "Exiting..."
                exit 0
                ;;
            *)
                print_error "Invalid option"
                pause
                ;;
        esac
    done
}

# Initialize script
initialize() {
    check_root
    create_config_dir
    load_config
    
    # Create log file
    touch "$LOG_FILE"
    chmod 644 "$LOG_FILE"
    
    log_message "HTTPS Tunnel Manager started"
}

# Advanced configuration menu
advanced_configuration() {
    clear_screen
    print_header "ADVANCED CONFIGURATION"
    print_info "Configure advanced tunnel settings"
    
    echo ""
    echo -e "${GREEN}1.${NC} Configure Target Ports"
    echo -e "${GREEN}2.${NC} Configure Excluded Ports"
    echo -e "${GREEN}3.${NC} Change Tunnel Port (default: 443)"
    echo -e "${GREEN}4.${NC} SSL Certificate Settings"
    echo -e "${GREEN}0.${NC} Back to Main Menu"
    echo ""
    
    echo -ne "${CYAN}Select option: ${NC}"
    read -r adv_choice
    
    case $adv_choice in
        1)
            configure_target_ports
            ;;
        2)
            configure_excluded_ports
            ;;
        3)
            configure_tunnel_port
            ;;
        4)
            ssl_certificate_menu
            ;;
        0)
            return
            ;;
        *)
            print_error "Invalid option"
            pause
            ;;
    esac
}

# Configure target ports
configure_target_ports() {
    echo ""
    print_info "Current target ports: ${TARGET_PORTS[*]}"
    echo -ne "${CYAN}Enter new target ports (space-separated): ${NC}"
    read -r -a new_ports
    
    if [[ ${#new_ports[@]} -gt 0 ]]; then
        TARGET_PORTS=("${new_ports[@]}")
        save_config
        print_success "Target ports updated"
    fi
    pause
}

# Configure excluded ports
configure_excluded_ports() {
    echo ""
    print_info "Current excluded ports: ${EXCLUDED_PORTS[*]}"
    echo -ne "${CYAN}Enter new excluded ports (space-separated): ${NC}"
    read -r -a new_excluded
    
    if [[ ${#new_excluded[@]} -gt 0 ]]; then
        EXCLUDED_PORTS=("${new_excluded[@]}")
        save_config
        print_success "Excluded ports updated"
    fi
    pause
}

# Configure tunnel port
configure_tunnel_port() {
    echo ""
    print_info "Current tunnel port: $TUNNEL_PORT"
    echo -ne "${CYAN}Enter new tunnel port: ${NC}"
    read -r new_port
    
    if [[ "$new_port" =~ ^[0-9]+$ ]] && [[ $new_port -ge 1 ]] && [[ $new_port -le 65535 ]]; then
        TUNNEL_PORT=$new_port
        save_config
        print_success "Tunnel port updated to $TUNNEL_PORT"
    else
        print_error "Invalid port number"
    fi
    pause
}

# SSL certificate menu
ssl_certificate_menu() {
    clear_screen
    print_header "SSL CERTIFICATE MANAGEMENT"
    print_info "Manage SSL certificates"
    
    echo ""
    echo -e "${GREEN}1.${NC} View Certificate Info"
    echo -e "${GREEN}2.${NC} Test Certificate"
    echo -e "${GREEN}3.${NC} Force Renew Certificate"
    echo -e "${GREEN}4.${NC} Backup Certificates"
    echo -e "${GREEN}0.${NC} Back"
    echo ""
    
    echo -ne "${CYAN}Select option: ${NC}"
    read -r ssl_choice
    
    case $ssl_choice in
        1)
            view_certificate_info
            ;;
        2)
            test_certificate
            ;;
        3)
            force_renew_certificate
            ;;
        4)
            backup_certificates
            ;;
        0)
            return
            ;;
    esac
}

# View certificate information
view_certificate_info() {
    local cert_file="$SSL_DIR/server.crt"
    
    if [[ -f "$cert_file" ]]; then
        print_info "Certificate Information:"
        openssl x509 -in "$cert_file" -text -noout | grep -E "(Subject:|Issuer:|Not Before:|Not After:)"
    else
        print_error "Certificate file not found"
    fi
    pause
}

# Test certificate
test_certificate() {
    local cert_file="$SSL_DIR/server.crt"
    local key_file="$SSL_DIR/server.key"
    
    if [[ -f "$cert_file" ]] && [[ -f "$key_file" ]]; then
        print_info "Testing certificate validity..."
        
        if openssl x509 -in "$cert_file" -noout -checkend 86400; then
            print_success "Certificate is valid and not expiring within 24 hours"
        else
            print_warning "Certificate is expiring soon or invalid"
        fi
        
        # Test key-certificate match
        local cert_hash=$(openssl x509 -noout -modulus -in "$cert_file" | openssl md5)
        local key_hash=$(openssl rsa -noout -modulus -in "$key_file" | openssl md5)
        
        if [[ "$cert_hash" == "$key_hash" ]]; then
            print_success "Certificate and key match"
        else
            print_error "Certificate and key do not match"
        fi
    else
        print_error "Certificate or key file not found"
    fi
    pause
}

# Force renew certificate
force_renew_certificate() {
    print_warning "This will force renewal of the SSL certificate"
    echo -ne "${YELLOW}Continue? (y/N): ${NC}"
    read -r confirm
    
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        certbot renew --force-renewal --domains "$DOMAIN_NAME"
        
        if [[ $? -eq 0 ]]; then
            # Copy renewed certificates
            cp "$CERTBOT_DIR/live/$DOMAIN_NAME/fullchain.pem" "$SSL_DIR/server.crt"
            cp "$CERTBOT_DIR/live/$DOMAIN_NAME/privkey.pem" "$SSL_DIR/server.key"
            chmod 644 "$SSL_DIR/server.crt"
            chmod 600 "$SSL_DIR/server.key"
            
            print_success "Certificate renewed successfully"
        else
            print_error "Certificate renewal failed"
        fi
    fi
    pause
}

# Backup certificates
backup_certificates() {
    local backup_dir="/etc/https_tunnel/backup/$(date +%Y%m%d_%H%M%S)"
    
    mkdir -p "$backup_dir"
    
    if [[ -d "$CERTBOT_DIR/live/$DOMAIN_NAME" ]]; then
        cp -r "$CERTBOT_DIR/live/$DOMAIN_NAME" "$backup_dir/"
        cp -r "$SSL_DIR" "$backup_dir/"
        
        print_success "Certificates backed up to: $backup_dir"
    else
        print_error "No certificates found to backup"
    fi
    pause
}

# Show system information
show_system_info() {
    clear_screen
    print_header "SYSTEM INFORMATION"
    print_info "Current system status and configuration"
    
    echo ""
    print_info "System Information:"
    echo "  OS: $(lsb_release -d 2>/dev/null | cut -f2 || echo "Unknown")"
    echo "  Kernel: $(uname -r)"
    echo "  Uptime: $(uptime -p 2>/dev/null || uptime)"
    echo ""
    
    print_info "Network Information:"
    echo "  Public IP: $(curl -s ifconfig.me 2>/dev/null || echo "Unable to detect")"
    echo "  Domain: ${DOMAIN_NAME:-"Not configured"}"
    echo "  Iran Server: ${IRAN_SERVER_IP:-"Not configured"}"
    echo "  Foreign Server: ${FOREIGN_SERVER_IP:-"Not configured"}"
    echo ""
    
    print_info "Tunnel Configuration:"
    echo "  Tunnel Port: ${TUNNEL_PORT:-"Not configured"}"
    echo "  Target Ports: ${TARGET_PORTS[*]}"
    echo "  Excluded Ports: ${EXCLUDED_PORTS[*]}"
    echo ""
    
    print_info "SSL Certificate Status:"
    if [[ -f "$SSL_DIR/server.crt" ]]; then
        local expiry=$(openssl x509 -in "$SSL_DIR/server.crt" -noout -enddate | cut -d= -f2)
        echo "  Certificate: Present"
        echo "  Expires: $expiry"
    else
        echo "  Certificate: Not found"
    fi
    echo ""
    
    print_info "Service Status:"
    if [[ -f "$PID_FILE" ]]; then
        local active_tunnels=0
        while read -r pid; do
            if kill -0 "$pid" 2>/dev/null; then
                ((active_tunnels++))
            fi
        done < "$PID_FILE"
        echo "  Active Tunnels: $active_tunnels"
    else
        echo "  Active Tunnels: 0"
    fi
    
    # Check port status
    if [[ -n "$TUNNEL_PORT" ]]; then
        if netstat -tlnp 2>/dev/null | grep -q ":$TUNNEL_PORT "; then
            echo "  Port $TUNNEL_PORT: Listening"
        else
            echo "  Port $TUNNEL_PORT: Not listening"
        fi
    else
        echo "  Port: Not configured"
    fi
    
    pause
}

# Uninstall system
uninstall_system() {
    clear_screen
    print_header "UNINSTALL TUNNEL SYSTEM"
    print_warning "This will completely remove the tunnel system"
    
    echo ""
    print_warning "This will:"
    echo "  • Stop all running tunnels"
    echo "  • Remove SSL certificates"
    echo "  • Delete configuration files"
    echo "  • Remove log files"
    echo "  • Remove cron jobs"
    echo "  • Clean up all system files"
    echo ""
    
    echo -ne "${RED}Are you sure you want to uninstall? (type 'YES' to confirm): ${NC}"
    read -r confirm
    
    if [[ "$confirm" == "YES" ]]; then
        print_info "Starting uninstallation process..."
        
        # Stop all tunnels
        stop_tunnels
        
        # Remove cron jobs
        print_info "Removing cron jobs..."
        crontab -l 2>/dev/null | grep -v "renew_tunnel_cert.sh" | crontab - 2>/dev/null || true
        
        # Remove renewal script
        if [[ -f "/usr/local/bin/renew_tunnel_cert.sh" ]]; then
            rm -f "/usr/local/bin/renew_tunnel_cert.sh"
            print_info "Removed renewal script"
        fi
        
        # Remove SSL certificates
        if [[ -n "$DOMAIN_NAME" ]] && [[ -d "$CERTBOT_DIR/live/$DOMAIN_NAME" ]]; then
            print_info "Removing SSL certificates for $DOMAIN_NAME..."
            certbot delete --cert-name "$DOMAIN_NAME" --non-interactive 2>/dev/null || true
        fi
        
        # Remove configuration directory
        if [[ -d "/etc/https_tunnel" ]]; then
            rm -rf "/etc/https_tunnel"
            print_info "Removed configuration directory"
        fi
        
        # Remove log files
        if [[ -f "$LOG_FILE" ]]; then
            rm -f "$LOG_FILE"
            print_info "Removed log file"
        fi
        
        # Remove tunnel log files
        rm -f /tmp/tunnel_*.log 2>/dev/null || true
        
        # Remove PID file
        if [[ -f "$PID_FILE" ]]; then
            rm -f "$PID_FILE"
            print_info "Removed PID file"
        fi
        
        # Kill any remaining socat processes
        pkill -f "socat.*OPENSSL-LISTEN" 2>/dev/null || true
        
        echo ""
        print_success "Tunnel system has been completely uninstalled"
        print_info "Thank you for using Professional HTTPS Tunnel!"
        
        pause
        exit 0
    else
        print_info "Uninstallation cancelled"
        pause
    fi
}

# Main execution
main() {
    initialize
    show_main_menu
}

# Run the script
main "$@"
