# Fitness Booking Webhook Server

A dedicated webhook server for handling Shopify webhooks in the fitness booking system.

## Overview

This webhook server is responsible for processing Shopify webhooks and syncing data between Shopify and the fitness booking system. It runs independently from the main backend API.

## Features

- **Customer Sync**: Automatically creates/updates user profiles when customers are created/updated in Shopify
- **Order Processing**: Processes orders to create student plans and credit balances
- **Product Sync**: Syncs Shopify products as fitness class plans
- **Refund Handling**: Manages order cancellations and refunds
- **Security**: Verifies webhook authenticity using HMAC signatures

## Port Configuration

- **Default Port**: 3002
- **Health Check**: `http://localhost:3002/health`
- **Webhook Endpoint**: `http://localhost:3002/webhooks`

## Environment Variables

Copy `env.example` to `.env` and configure:

```bash
# Server Configuration
PORT=3002
NODE_ENV=development

# Supabase Configuration
SUPABASE_URL=your_supabase_url_here
SUPABASE_SERVICE_ROLE_KEY=your_supabase_service_role_key_here
SUPABASE_ANON_KEY=your_supabase_anon_key_here

# Shopify Configuration
SHOPIFY_WEBHOOK_SECRET=your_shopify_webhook_secret_here
SHOPIFY_SHOP_DOMAIN=your-shop.myshopify.com
SHOPIFY_ACCESS_TOKEN=your_shopify_access_token_here

# Backend API URL
BACKEND_API_URL=http://localhost:3001
```

## Installation

```bash
cd webhook-server
npm install
```

## Development

```bash
npm run dev
```

## Production

```bash
npm start
```

## Webhook Endpoints

### Main Webhook Handler
- `POST /webhooks` - Handles all Shopify webhooks based on topic

### Specific Handlers
- `POST /webhooks/customers` - Customer creation/update
- `POST /webhooks/orders` - Order creation/processing
- `POST /webhooks/orders/cancelled` - Order cancellation/refund
- `POST /webhooks/products` - Product creation/update

### Utility Endpoints
- `POST /webhooks/sync-products` - Manual product sync
- `GET /health` - Health check

## Shopify Webhook Topics

The server handles these Shopify webhook topics:

- `customers/create`
- `customers/update`
- `orders/create`
- `orders/paid`
- `orders/cancelled`
- `orders/refund`
- `products/create`
- `products/update`

## Security

- **HMAC Verification**: All webhooks are verified using Shopify's HMAC signature
- **CORS Protection**: Configured to allow only specified origins
- **Helmet**: Security headers enabled
- **Rate Limiting**: Built-in protection against abuse

## Database Integration

The webhook server integrates with Supabase to:

- Create/update user profiles
- Manage student plans
- Track plan purchases
- Handle credit transactions
- Sync product/plan data

## Error Handling

- Comprehensive error logging
- Graceful error responses
- Automatic retry mechanisms for failed operations
- Detailed error messages for debugging

## Monitoring

- Health check endpoint for monitoring
- Structured logging with Morgan
- Error tracking and reporting
- Performance metrics

## Deployment

The webhook server can be deployed independently:

1. Set environment variables
2. Run `npm install`
3. Start with `npm start`
4. Configure reverse proxy to forward webhook requests
5. Update Shopify webhook URLs to point to the new server

## Architecture

```
Shopify Webhooks → Webhook Server (Port 3002) → Supabase Database
                                    ↓
                            Main Backend API (Port 3001)
```

This separation allows for:
- Independent scaling of webhook processing
- Better error isolation
- Dedicated resources for webhook handling
- Easier monitoring and debugging 