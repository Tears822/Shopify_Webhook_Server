# Webhook Setup Guide

## 🚨 Current Issue: 401 Unauthorized Errors

Your webhook server is rejecting Shopify's requests because of missing HMAC signature verification.

## 🔧 Step 1: Create .env File

Create `.env` file in `Customer_Account_Extension_Shopify/webhook-server/`:

```bash
# Server Configuration
PORT=5000
NODE_ENV=development

# Supabase Configuration
SUPABASE_URL=https://elhuaujvnnvojvzhdwyf.supabase.co
SUPABASE_SERVICE_ROLE_KEY=your_supabase_service_role_key_here

# Shopify Configuration - CRITICAL!
SHOPIFY_WEBHOOK_SECRET=your_webhook_secret_from_shopify_admin
SHOPIFY_SHOP_DOMAIN=your-shop.myshopify.com

# CORS Configuration
ALLOWED_ORIGINS=https://apimailbroker.ddns.net,http://localhost:5000
```

## 🔑 Step 2: Get Your Webhook Secret

### Method A: From Shopify Admin
1. Go to Shopify Admin → Settings → Notifications
2. Scroll to "Webhooks" section
3. Look for existing webhook or create new one
4. Copy the "Webhook secret" value

### Method B: From App Configuration
If using app-based webhooks, the secret is auto-generated when you deploy.

## 🚀 Step 3: Deploy Webhooks

### Option 1: App-Based (Recommended)
```bash
cd testing-app
shopify app deploy
```

### Option 2: Manual Setup
```bash
cd Customer_Account_Extension_Shopify/webhook-server
./setup-webhooks.sh
```

## 🔧 Step 4: Configure Reverse Proxy

Make sure your server at `apimailbroker.ddns.net` forwards requests to port 5000:

```nginx
# Nginx example
location /webhooks/ {
    proxy_pass http://localhost:5000/webhooks/;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
}
```

## 🧪 Step 5: Test Webhooks

1. Restart your webhook server
2. Create a test order in Shopify
3. Check webhook server logs for successful processing

## 🔍 Troubleshooting

### Still Getting 401 Errors?
1. Check `.env` file exists and has correct `SHOPIFY_WEBHOOK_SECRET`
2. Verify webhook secret matches Shopify Admin
3. Ensure raw body parsing is enabled (already configured)

### Webhook Not Receiving Requests?
1. Check reverse proxy configuration
2. Verify webhook URLs in Shopify Admin
3. Test with ngrok for local development

## 📋 Expected Webhook Payloads

### Customer Created/Updated
- Endpoint: `/webhooks/customers`
- Creates user in `users` table
- Creates student profile in `students` table

### Order Created/Paid
- Endpoint: `/webhooks/orders`  
- Creates `plan_purchases` record
- Creates `student_plans` with credits
- Creates initial `credit_transactions`

### Order Cancelled/Refunded
- Endpoint: `/webhooks/orders/cancelled`
- Expires `student_plans`
- Cancels active `bookings`
- Creates refund `credit_transactions`

### Product Created/Updated
- Endpoint: `/webhooks/products`
- Updates `plans` table with product info 