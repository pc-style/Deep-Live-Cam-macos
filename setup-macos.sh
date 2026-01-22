#!/bin/bash

# macOS Automatic Setup Script for UV and Project Dependencies
# This script is interactive and handles all installation and configuration tasks

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}INFO:${NC} $1"
}

log_success() {
    echo -e "${GREEN}SUCCESS:${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}WARNING:${NC} $1"
}

log_error() {
    echo -e "${RED}ERROR:${NC} $1"
}

# Check macOS version
check_macos_version() {
    log_info "Checking macOS version..."
    local macos_version=$(sw_vers -productVersion)
    local major_version=$(echo "$macos_version" | cut -d '.' -f 1)
    log_info "Running macOS $macos_version"
    
    if [ "$major_version" -lt 12 ]; then
        log_warning "This script is tested on macOS 12 (Monterey) and later. Some features may not work on older versions."
    fi
}

# Check if Homebrew is installed
check_homebrew() {
    if ! command -v brew &> /dev/null; then
        log_info "Homebrew not found. Installing Homebrew..."
        
        read -p "Do you want to install Homebrew? (Y/n): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
            
            # Add Homebrew to PATH
            if [ -x "$(command -v brew)" ]; then
                eval "$(/opt/homebrew/bin/brew shellenv)"
            fi
        else
            log_error "Homebrew is required for installing dependencies. Exiting..."
            exit 1
        fi
    else
        log_success "Homebrew already installed"
    fi
}

# Update Homebrew
update_homebrew() {
    log_info "Updating Homebrew..."
    brew update
    log_success "Homebrew updated"
}

# Check if UV is installed
check_uv() {
    if ! command -v uv &> /dev/null; then
        log_info "UV not found. Installing UV..."
        
        read -p "Do you want to install UV? (Y/n): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            if command -v pip3 &> /dev/null; then
                pip3 install uv
            else
                log_warning "pip3 not found. Installing Python first..."
                install_python
                pip3 install uv
            fi
        else
            log_error "UV is required for venv management. Exiting..."
            exit 1
        fi
    else
        log_success "UV already installed"
    fi
    
    # Check UV version
    local uv_version=$(uv --version)
    log_info "UV version: $uv_version"
}

# Install Python 3.10 if not available
install_python() {
    log_info "Checking Python installation..."
    
    # Check if Python 3.10 is available
    if command -v python3.10 &> /dev/null; then
        log_success "Python 3.10 already available"
        return
    fi
    
    log_info "Python 3.10 not found. Installing Python..."
    
    # Try to install via Homebrew
    if command -v brew &> /dev/null; then
        log_info "Installing Python 3.10 via Homebrew..."
        brew install python@3.10
        
        # Check if installation succeeded
        if command -v python3.10 &> /dev/null; then
            log_success "Python 3.10 installed successfully"
        else
            log_error "Failed to install Python 3.10 via Homebrew"
            exit 1
        fi
    else
        log_error "Homebrew is required to install Python 3.10. Exiting..."
        exit 1
    fi
}

# Create or update UV virtual environment with Python 3.10
setup_venv() {
    log_info "Setting up virtual environment with Python 3.10..."
    
    # Check if venv already exists
    if [ -d ".venv" ]; then
        log_warning "Virtual environment already exists"
        
        read -p "Do you want to recreate the virtual environment? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            log_info "Removing existing virtual environment..."
            rm -rf .venv
        else
            log_info "Using existing virtual environment"
            
            # Check Python version in venv
            local venv_python_version=$(uv run python --version 2>&1 || echo "Unknown")
            if [[ "$venv_python_version" != *"3.10"* ]]; then
                log_warning "Virtual environment is using Python $venv_python_version, not 3.10"
                
                read -p "Do you want to recreate venv with Python 3.10? (Y/n): " -n 1 -r
                echo
                if [[ $REPLY =~ ^[Yy]$ ]]; then
                    log_info "Removing existing virtual environment..."
                    rm -rf .venv
                else
                    log_warning "Continuing with existing Python version..."
                    return
                fi
            else
                log_success "Virtual environment is using Python 3.10"
                return
            fi
        fi
    fi
    
    # Create new venv with Python 3.10
    log_info "Creating virtual environment with Python 3.10..."
    if uv venv --python 3.10 .venv; then
        log_success "Virtual environment created successfully"
    else
        log_error "Failed to create virtual environment with Python 3.10"
        
        # Try fallback to system Python 3.10
        if command -v python3.10 &> /dev/null; then
            log_info "Trying to create venv using system Python 3.10..."
            if python3.10 -m venv .venv; then
                log_success "Virtual environment created successfully"
            else
                log_error "Failed to create virtual environment"
                exit 1
            fi
        else
            log_error "Python 3.10 not found on system"
            exit 1
        fi
    fi
}

# Install project dependencies
install_dependencies() {
    log_info "Installing project dependencies..."
    
    # Check if requirements.txt exists
    if [ ! -f "requirements.txt" ]; then
        log_error "requirements.txt not found in current directory"
        exit 1
    fi
    
    log_info "Installing dependencies from requirements.txt..."
    if uv pip install -r requirements.txt; then
        log_success "Dependencies installed successfully"
    else
        log_warning "Failed to install all dependencies using UV. Trying pip..."
        
        # Try with pip if UV fails
        if source .venv/bin/activate && pip install -r requirements.txt; then
            log_success "Dependencies installed successfully using pip"
            deactivate
        else
            log_error "Failed to install dependencies"
            exit 1
        fi
    fi
}

# Verify installation
verify_installation() {
    log_info "Verifying installation..."
    
    # Test Python version
    local python_version=$(uv run python --version)
    if [[ "$python_version" == *"3.10"* ]]; then
        log_success "Python version: $python_version"
    else
        log_error "Expected Python 3.10, got: $python_version"
        exit 1
    fi
    
    # Test basic functionality
    log_info "Testing project imports..."
    if uv run python -c "import sys, modules.utilities; print('✓ Project modules imported successfully')" 2>&1; then
        log_success "Project modules imported successfully"
    else
        log_warning "Some modules may not be available yet"
    fi
}

# Create run script for easy execution
create_run_script() {
    log_info "Creating run script..."
    
    cat > run-uv.sh << 'EOF'
#!/bin/bash

# Run script using UV virtual environment

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
    echo -e "${BLUE}INFO:${NC} $1"
}

log_success() {
    echo -e "${GREEN}SUCCESS:${NC} $1"
}

log_error() {
    echo -e "${RED}ERROR:${NC} $1"
}

# Check if virtual environment exists
if [ ! -d ".venv" ]; then
    log_error "Virtual environment not found. Please run setup-macos.sh first"
    exit 1
fi

# Check if run.py exists
if [ ! -f "run.py" ]; then
    log_error "run.py not found in current directory"
    exit 1
fi

# Run the application with UV
log_info "Running application..."
uv run python run.py "$@"

if [ $? -eq 0 ]; then
    log_success "Application ran successfully"
else
    log_error "Application exited with error code $?"
fi
EOF

    chmod +x run-uv.sh
    log_success "Created run-uv.sh script"
}

# Cleanup function (runs on script exit)
cleanup() {
    log_info "Cleaning up temporary files..."
    rm -f /tmp/uv-setup*.log
}

# Main installation process
main() {
    log_info "=== Starting macOS Setup for UV and Project ==="
    log_info "Project Directory: $(pwd)"
    
    # Register cleanup function
    trap cleanup EXIT
    
    # Run installation steps
    check_macos_version
    check_homebrew
    update_homebrew
    install_python
    check_uv
    setup_venv
    install_dependencies
    verify_installation
    create_run_script
    
    log_success "=== Setup Complete! ==="
    echo
    log_info "To run the application:"
    echo "  - Directly: ./run-uv.sh"
    echo "  - With arguments: ./run-uv.sh --arg1 --arg2"
    echo
    log_info "To manage dependencies:"
    echo "  - Install new packages: uv pip install package-name"
    echo "  - Update packages: uv pip install --upgrade package-name"
    echo "  - Add to requirements: uv pip freeze > requirements.txt"
}

# Handle errors
handle_error() {
    log_error "Script failed at line $1"
    log_error "Error: $(sed -n "$1p" "$0")"
    exit 1
}

trap 'handle_error $LINENO' ERR

# Check if script is running in macOS
if [ "$(uname -s)" != "Darwin" ]; then
    log_error "This script is only intended to run on macOS"
    exit 1
fi

# Check if user has sufficient permissions
if [ "$(id -u)" -eq 0 ]; then
    log_warning "Running as root. Some operations may require sudo."
fi

# Check if current directory contains project files
if [ ! -f "run.py" ] || [ ! -f "requirements.txt" ]; then
    log_error "This script must be run from the project directory containing run.py and requirements.txt"
    exit 1
fi

# Start installation process
read -p "Do you want to start the installation? (Y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    main
else
    log_info "Installation cancelled by user"
    exit 0
fi
