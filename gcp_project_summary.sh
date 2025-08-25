#!/bin/bash

# Function to show usage
show_usage() {
    echo "Usage: $0 [PROJECT_ID] [--all|-a]"
    echo ""
    echo "Parameters:"
    echo "  PROJECT_ID    : GCP project ID to analyze (optional, uses current project if not specified)"
    echo "  --all, -a     : Include default VPC, subnets, routes, and firewall rules in output"
    echo ""
    echo "Examples:"
    echo "  $0                      # Analyze current project, show only custom resources"
    echo "  $0 my-project          # Analyze specific project, show only custom resources"
    echo "  $0 --all               # Analyze current project, show all resources including defaults"
    echo "  $0 my-project --all    # Analyze specific project, show all resources including defaults"
    echo "  $0 -a                  # Same as --all"
    echo "  $0 my-project -a       # Same as my-project --all"
}

# Parse arguments
PROJECT=""
SHOW_ALL=false

for arg in "$@"; do
    case $arg in
        --all|-a)
            SHOW_ALL=true
            shift
            ;;
        --help|-h)
            show_usage
            exit 0
            ;;
        *)
            if [ -z "$PROJECT" ]; then
                PROJECT="$arg"
            fi
            shift
            ;;
    esac
done

# Function to get project ID
get_project() {
    if [ -n "$PROJECT" ]; then
        echo "$PROJECT"
    else
        current_project=$(gcloud config get-value project 2>/dev/null)
        if [ -z "$current_project" ]; then
            echo "Error: No project specified and no current project set in gcloud config."
            show_usage
            exit 1
        fi
        echo "$current_project"
    fi
}

# Main analysis function
analyze_project() {
    local project=$1
    local show_all=$2
    
    echo "=== ANALYZING NETWORK RESOURCES for: $project ==="
    if [ "$show_all" = true ]; then
        echo "Mode: Showing ALL resources (including defaults)"
    else
        echo "Mode: Showing CUSTOM resources only (filtering out defaults)"
    fi
    echo ""
    
    # Networks
    echo "📡 NETWORKS:"
    if [ "$show_all" = true ]; then
        gcloud compute networks list --project=$project 2>/dev/null
    else
        custom_networks=$(gcloud compute networks list --project=$project --filter="NOT name:default" --format="value(name)" 2>/dev/null)
        if [ -n "$custom_networks" ]; then
            echo "✓ Custom Networks Found:"
            gcloud compute networks list --project=$project --filter="NOT name:default"
        else
            echo "✗ No custom networks found (using default network only)"
        fi
    fi
    echo ""
    
    # Subnets
    echo "🌐 SUBNETS:"
    if [ "$show_all" = true ]; then
        gcloud compute networks subnets list --project=$project 2>/dev/null
    else
        custom_subnets=$(gcloud compute networks subnets list --project=$project --filter="NOT network:default" --format="value(name)" 2>/dev/null)
        if [ -n "$custom_subnets" ]; then
            echo "✓ Custom Subnets Found:"
            gcloud compute networks subnets list --project=$project --filter="NOT network:default"
        else
            echo "✗ No custom subnets found (using default subnets only)"
        fi
    fi
    echo ""
    
    # Routes
    echo "🛤️  ROUTES:"
    if [ "$show_all" = true ]; then
        gcloud compute routes list --project=$project 2>/dev/null
    else
        custom_routes=$(gcloud compute routes list --project=$project --filter="NOT nextHopGateway:default-internet-gateway AND NOT name~'^default-route'" --format="value(name)" 2>/dev/null)
        if [ -n "$custom_routes" ]; then
            echo "✓ Custom Routes Found:"
            gcloud compute routes list --project=$project --filter="NOT nextHopGateway:default-internet-gateway AND NOT name~'^default-route'"
        else
            echo "✗ No custom routes found (using default routes only)"
        fi
    fi
    echo ""
    
    # Firewall Rules
    echo "🔥 FIREWALL RULES:"
    if [ "$show_all" = true ]; then
        gcloud compute firewall-rules list --project=$project --format="table(name,direction,priority,sourceRanges,allowed)" 2>/dev/null
    else
        custom_firewall=$(gcloud compute firewall-rules list --project=$project --filter="NOT name~'^default-'" --format="value(name)" 2>/dev/null)
        if [ -n "$custom_firewall" ]; then
            echo "✓ Custom Firewall Rules Found:"
            gcloud compute firewall-rules list --project=$project --filter="NOT name~'^default-'" --format="table(name,direction,priority,sourceRanges,allowed)"
        else
            echo "✗ No custom firewall rules found (using default rules only)"
        fi
    fi
    echo ""
    
    # Load Balancers (always show - no defaults)
    echo "⚖️  LOAD BALANCERS:"
    forwarding_rules=$(gcloud compute forwarding-rules list --project=$project --format="value(name)" 2>/dev/null)
    if [ -n "$forwarding_rules" ]; then
        echo "✓ Load Balancer Forwarding Rules Found:"
        gcloud compute forwarding-rules list --project=$project --format="table(name,region,IPAddress,target.basename(),ports)"
    else
        echo "✗ No load balancers found"
    fi
    echo ""
    
    # Cloud Routers (always show - no defaults)
    echo "🔄 CLOUD ROUTERS:"
    routers=$(gcloud compute routers list --project=$project --format="value(name)" 2>/dev/null)
    if [ -n "$routers" ]; then
        echo "✓ Cloud Routers Found:"
        gcloud compute routers list --project=$project --format="table(name,region,network.basename())"
    else
        echo "✗ No cloud routers found"
    fi
    echo ""
    
    # Cloud NAT (always show - no defaults)
    echo "🌍 CLOUD NAT:"
    nats=$(gcloud compute routers nats list --project=$project --format="value(name)" 2>/dev/null)
    if [ -n "$nats" ]; then
        echo "✓ Cloud NAT Gateways Found:"
        gcloud compute routers nats list --project=$project --format="table(name,router,region,natIpAllocateOption)"
    else
        echo "✗ No cloud NAT gateways found"
    fi
    echo ""
    
    # VPN (always show - no defaults)
    echo "🔐 VPN:"
    vpn_tunnels=$(gcloud compute vpn-tunnels list --project=$project --format="value(name)" 2>/dev/null)
    vpn_gateways=$(gcloud compute vpn-gateways list --project=$project --format="value(name)" 2>/dev/null)
    if [ -n "$vpn_tunnels" ] || [ -n "$vpn_gateways" ]; then
        if [ -n "$vpn_tunnels" ]; then
            echo "✓ VPN Tunnels Found:"
            gcloud compute vpn-tunnels list --project=$project --format="table(name,region,targetVpnGateway.basename(),status)"
        fi
        if [ -n "$vpn_gateways" ]; then
            echo "✓ VPN Gateways Found:"
            gcloud compute vpn-gateways list --project=$project --format="table(name,region,network.basename())"
        fi
    else
        echo "✗ No VPN tunnels or gateways found"
    fi
    echo ""
    
    # DNS (always show - no defaults)
    echo "🌐 DNS:"
    dns_zones=$(gcloud dns managed-zones list --project=$project --format="value(name)" 2>/dev/null)
    if [ -n "$dns_zones" ]; then
        echo "✓ DNS Managed Zones Found:"
        gcloud dns managed-zones list --project=$project --format="table(name,dnsName,visibility)"
    else
        echo "✗ No DNS managed zones found"
    fi
    echo ""
    
    # VPC Peerings (always show - no defaults)
    echo "🤝 VPC PEERING:"
    peerings=$(gcloud compute networks peerings list --project=$project --format="value(name)" 2>/dev/null)
    if [ -n "$peerings" ]; then
        echo "✓ VPC Peerings Found:"
        gcloud compute networks peerings list --project=$project --format="table(name,network.basename(),peerProject,state)"
    else
        echo "✗ No VPC peerings found"
    fi
    echo ""
    
    echo "=== ANALYSIS COMPLETE ==="
}

# Main execution
PROJECT_ID=$(get_project)
echo "Analyzing project: $PROJECT_ID"
echo ""

# Check if we have access to the project
if ! gcloud projects describe "$PROJECT_ID" >/dev/null 2>&1; then
    echo "Error: Cannot access project '$PROJECT_ID'. Please check:"
    echo "1. Project ID is correct"
    echo "2. You have the necessary permissions"
    echo "3. Project exists and is not deleted"
    exit 1
fi

analyze_project "$PROJECT_ID" "$SHOW_ALL"
