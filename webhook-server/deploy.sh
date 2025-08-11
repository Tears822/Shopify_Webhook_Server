#!/bin/bash

# Webhook Server Deployment Script
# This script deploys the webhook server to a VPS

set -e

echo "🚀 Starting Webhook Server Deployment..."

# Check if .env file exists
if [ ! -f ".env" ]; then
    echo "❌ Error: .env file not found!"
    echo "Please create .env file from env.example and configure your environment variables."
    exit 1
fi

# Check if required environment variables are set
source .env

required_vars=(
    "PORT"
    "SUPABASE_URL"
    "SUPABASE_SERVICE_ROLE_KEY"
    "SHOPIFY_WEBHOOK_SECRET"
    "SHOPIFY_SHOP_DOMAIN"
    "SHOPIFY_ACCESS_TOKEN"
)

for var in "${required_vars[@]}"; do
    if [ -z "${!var}" ]; then
        echo "❌ Error: $var is not set in .env file"
        exit 1
    fi
done

echo "✅ Environment variables validated"

# Install dependencies
echo "📦 Installing dependencies..."
npm install --production

# Create logs directory
mkdir -p logs

# Create systemd service file
echo "🔧 Creating systemd service..."
sudo tee /etc/systemd/system/shopify-webhook-server.service > /dev/null <<EOF
[Unit]
Description=Shopify Webhook Server
After=network.target

[Service]
Type=simple
User=$USER
WorkingDirectory=$(pwd)
Environment=NODE_ENV=production
ExecStart=/usr/bin/node src/index.js
Restart=always
RestartSec=10
StandardOutput=append:/var/log/shopify-webhook-server.log
StandardError=append:/var/log/shopify-webhook-server.error.log

[Install]
WantedBy=multi-user.target
EOF

# Reload systemd and enable service
echo "🔄 Reloading systemd..."
sudo systemctl daemon-reload
sudo systemctl enable shopify-webhook-server

# Start the service
echo "▶️ Starting webhook server..."
sudo systemctl start shopify-webhook-server

# Check service status
echo "📊 Checking service status..."
sleep 3
sudo systemctl status shopify-webhook-server --no-pager

# Test the health endpoint
echo "🏥 Testing health endpoint..."
sleep 2
if curl -f http://localhost:$PORT/health > /dev/null 2>&1; then
    echo "✅ Webhook server is running and healthy!"
else
    echo "❌ Health check failed. Check logs:"
    sudo journalctl -u shopify-webhook-server -n 20
    exit 1
fi

echo ""
echo "🎉 Webhook Server Deployment Complete!"
echo ""
echo "📋 Service Information:"
echo "   Service Name: shopify-webhook-server"
echo "   Port: $PORT"
echo "   Status: $(sudo systemctl is-active shopify-webhook-server)"
echo ""
echo "🔧 Useful Commands:"
echo "   View logs: sudo journalctl -u shopify-webhook-server -f"
echo "   Restart: sudo systemctl restart shopify-webhook-server"
echo "   Stop: sudo systemctl stop shopify-webhook-server"
echo "   Status: sudo systemctl status shopify-webhook-server"
echo ""
echo "🌐 Webhook URL: http://your-domain.com:$PORT/webhooks"
echo "   Health Check: http://your-domain.com:$PORT/health"
echo ""
echo "⚠️  Don't forget to:"
echo "   1. Configure your domain in nginx/apache"
echo "   2. Set up SSL certificates"
echo "   3. Configure Shopify webhooks to point to your domain"
echo "   4. Set up a cron job to expire plans daily" 