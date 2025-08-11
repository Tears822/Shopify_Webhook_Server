#!/bin/bash

# Setup Webhooks for Fitness Booking System
# Run this script to configure all necessary webhooks

echo "🔗 Setting up Shopify webhooks for fitness booking system..."

# Make sure you have your server URL (remove the /webhooks part since we add it in each endpoint)
SERVER_URL="https://apimailbroker.ddns.net"  # Base URL without /webhooks

# Customer webhooks
echo "Creating customer webhooks..."
shopify app generate webhook --topic=customers/create --url="$SERVER_URL/webhooks/customers"
shopify app generate webhook --topic=customers/update --url="$SERVER_URL/webhooks/customers"

# Order webhooks  
echo "Creating order webhooks..."
shopify app generate webhook --topic=orders/create --url="$SERVER_URL/webhooks/orders"
shopify app generate webhook --topic=orders/paid --url="$SERVER_URL/webhooks/orders" 
shopify app generate webhook --topic=orders/cancelled --url="$SERVER_URL/webhooks/orders/cancelled"
shopify app generate webhook --topic=orders/updated --url="$SERVER_URL/webhooks/orders"

# Refund webhooks
echo "Creating refund webhooks..."
shopify app generate webhook --topic=refunds/create --url="$SERVER_URL/webhooks/orders/cancelled"

# Product webhooks (optional - for plan updates)
echo "Creating product webhooks..."
shopify app generate webhook --topic=products/create --url="$SERVER_URL/webhooks/products"
shopify app generate webhook --topic=products/update --url="$SERVER_URL/webhooks/products"

echo "✅ All webhooks created successfully!"
echo ""
echo "🔧 Next steps:"
echo "1. Make sure your webhook server is running and accessible at $SERVER_URL"
echo "2. Configure your reverse proxy to forward :80/443 to :5000"
echo "3. Set SHOPIFY_WEBHOOK_SECRET in your .env file"
echo "4. Test each webhook by triggering the corresponding events in Shopify" 