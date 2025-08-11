const express = require('express');
const crypto = require('crypto');
const { supabase } = require('../config/supabase');

const router = express.Router();

// Verify Shopify webhook authenticity (simplified approach like the sample)
function verifyShopifyWebhook(req) {
  const shopifyWebhookSecret = process.env.SHOPIFY_WEBHOOK_SECRET;
  if (!shopifyWebhookSecret) {
    console.error('SHOPIFY_WEBHOOK_SECRET not configured');
    return false;
  }

  const hmacHeader = req.get('x-shopify-hmac-sha256');
  if (!hmacHeader) {
    console.error('Missing x-shopify-hmac-sha256 header');
    return false;
  }

  const generatedHmac = crypto
    .createHmac('sha256', shopifyWebhookSecret)
    .update(req.rawBody, 'utf8')
    .digest('base64');

  return hmacHeader === generatedHmac;
}

// Helper function to find or create user from Shopify customer
async function findOrCreateUser(shopifyCustomer) {
  const { data: existingUser } = await supabase
    .from('users')
    .select('*')
    .eq('shopify_customer_id', shopifyCustomer.id.toString())
    .single();

  if (existingUser) {
    return existingUser;
  }

  const { data: newUser, error } = await supabase
    .from('users')
    .insert({
      shopify_customer_id: shopifyCustomer.id.toString(),
      email: shopifyCustomer.email,
      first_name: shopifyCustomer.first_name || '',
      last_name: shopifyCustomer.last_name || '',
      phone_number: shopifyCustomer.phone || null,
      role: 'user',
      created_at: new Date().toISOString()
    })
    .select()
    .single();

  if (error) {
    console.error('Error creating user:', error);
    throw new Error('Failed to create user');
  }

  return newUser;
}

// Helper function to find or create student profile
async function findOrCreateStudent(user) {
  const { data: existingStudent } = await supabase
    .from('students')
    .select('*')
    .eq('user_id', user.id)
    .single();

  if (existingStudent) {
    return existingStudent;
  }

  const { data: newStudent, error } = await supabase
    .from('students')
    .insert({
      user_id: user.id,
      full_name: `${user.first_name} ${user.last_name}`.trim(),
      birthdate: '1990-01-01', // Default birthdate
      phone_number: user.phone_number,
      disclaimer_signed: false,
      fitness_level: 'beginner'
    })
    .select()
    .single();

  if (error) {
    console.error('Error creating student:', error);
    throw new Error('Failed to create student profile');
  }

  return newStudent;
}

// Helper function to find plan by Shopify product/variant ID
async function findPlanByShopifyId(productId, variantId) {
  let query = supabase
    .from('plans')
    .select('*')
    .eq('shopify_product_id', productId.toString())
    .eq('is_active', true);

  if (variantId) {
    query = query.eq('shopify_variant_id', variantId.toString());
  }

  const { data: plan } = await query.single();
  return plan;
}

// Helper function to create student plan from purchase
async function createStudentPlan(purchase, student, plan) {
  const startDate = new Date();
  const endDate = new Date(startDate.getTime() + (plan.duration_days * 24 * 60 * 60 * 1000));

  const { data: studentPlan, error } = await supabase
    .from('student_plans')
    .insert({
      student_id: student.id,
      plan_id: plan.id,
      purchase_id: purchase.id,
      start_date: startDate.toISOString().split('T')[0],
      end_date: endDate.toISOString().split('T')[0],
      initial_credits: plan.credits * purchase.quantity,
      remaining_credits: plan.credits * purchase.quantity,
      is_unlimited: plan.is_unlimited,
      status: 'active'
    })
    .select()
    .single();

  if (error) {
    console.error('Error creating student plan:', error);
    throw new Error('Failed to create student plan');
  }

  // Create initial credit transaction
  await createCreditTransaction({
    student_plan_id: studentPlan.id,
    transaction_type: 'credit',
    amount: plan.credits * purchase.quantity,
    reference_id: purchase.id,
    reference_type: 'purchase',
    description: `Plan purchase: ${plan.name} (${purchase.quantity} x ${plan.credits} credits)`
  });

  return studentPlan;
}

// Helper function to create credit transaction
async function createCreditTransaction({
  student_plan_id,
  transaction_type,
  amount,
  reference_id = null,
  reference_type = null,
  description = null,
  created_by = null
}) {
  // Get current balance
  const { data: studentPlan } = await supabase
    .from('student_plans')
    .select('remaining_credits')
    .eq('id', student_plan_id)
    .single();

  if (!studentPlan) {
    throw new Error('Student plan not found');
  }

  const balanceBefore = studentPlan.remaining_credits;
  let balanceAfter;

  // Calculate new balance
  switch (transaction_type) {
    case 'credit':
    case 'refund':
      balanceAfter = balanceBefore + amount;
      break;
    case 'debit':
      balanceAfter = Math.max(0, balanceBefore - amount);
      break;
    case 'adjustment':
      balanceAfter = balanceBefore + amount; // Can be negative for adjustments
      break;
    default:
      throw new Error('Invalid transaction type');
  }

  // Create transaction record
  const { data: transaction, error: transactionError } = await supabase
    .from('credit_transactions')
    .insert({
      student_plan_id,
      transaction_type,
      amount,
      balance_before: balanceBefore,
      balance_after: balanceAfter,
      reference_id,
      reference_type,
      description,
      created_by
    })
    .select()
    .single();

  if (transactionError) {
    console.error('Error creating credit transaction:', transactionError);
    throw new Error('Failed to create credit transaction');
  }

  // Update student plan balance
  const { error: updateError } = await supabase
    .from('student_plans')
    .update({
      remaining_credits: balanceAfter,
      updated_at: new Date().toISOString()
    })
    .eq('id', student_plan_id);

  if (updateError) {
    console.error('Error updating student plan balance:', updateError);
    throw new Error('Failed to update student plan balance');
  }

  return transaction;
}

// Helper function to expire old plans
async function expireOldPlans() {
  const today = new Date().toISOString().split('T')[0];
  
  // Find all active plans that have expired
  const { data: expiredPlans } = await supabase
    .from('student_plans')
    .select('*')
    .eq('status', 'active')
    .lt('end_date', today);

  for (const plan of expiredPlans || []) {
    // Update plan status to expired
    await supabase
      .from('student_plans')
      .update({
        status: 'expired',
        updated_at: new Date().toISOString()
      })
      .eq('id', plan.id);

    // Create expiration transaction if there are remaining credits
    if (plan.remaining_credits > 0) {
      await createCreditTransaction({
        student_plan_id: plan.id,
        transaction_type: 'adjustment',
        amount: -plan.remaining_credits,
        reference_type: 'expiration',
        description: `Plan expired - ${plan.remaining_credits} credits forfeited`
      });
    }

    console.log(`Expired plan ${plan.id} with ${plan.remaining_credits} remaining credits`);
  }
}

// Helper function to update session spots
async function updateSessionSpots(sessionId) {
  // Count active bookings for this session
  const { data: activeBookings, count } = await supabase
    .from('bookings')
    .select('*', { count: 'exact' })
    .eq('session_id', sessionId)
    .eq('status', 'active');

  // Get session capacity
  const { data: session } = await supabase
    .from('sessions')
    .select('capacity')
    .eq('id', sessionId)
    .single();

  if (session) {
    const spotsTaken = count || 0;
    const spotsLeft = Math.max(0, session.capacity - spotsTaken);

    await supabase
      .from('sessions')
      .update({
        spots_taken: spotsTaken,
        spots_left: spotsLeft,
        updated_at: new Date().toISOString()
      })
      .eq('id', sessionId);
  }
}

// Webhook Handler: Customer Creation/Update
router.post('/customers', async (req, res) => {
  try {
    if (!verifyShopifyWebhook(req)) {
      console.error('Customer webhook HMAC verification failed');
      return res.status(401).send('Unauthorized');
    }

    const customer = req.body;
    console.log('Processing customer webhook:', customer.email);
    
    // Update or create user
    const { error } = await supabase
      .from('users')
      .upsert({
        shopify_customer_id: customer.id.toString(),
        email: customer.email,
        first_name: customer.first_name || '',
        last_name: customer.last_name || '',
        phone_number: customer.phone || null,
        updated_at: new Date().toISOString()
      }, {
        onConflict: 'shopify_customer_id'
      });

    if (error) {
      console.error('Error upserting customer:', error);
      return res.status(500).send('Error processing customer');
    }

    console.log(`✅ Customer processed: ${customer.email}`);
    res.status(200).send('OK');
  } catch (error) {
    console.error('Customer webhook error:', error);
    res.status(500).send('Internal server error');
  }
});

// Webhook Handler: Order Creation (Plan Purchase)
router.post('/orders', async (req, res) => {
  try {
    if (!verifyShopifyWebhook(req)) {
      console.error('Order webhook HMAC verification failed');
      return res.status(401).send('Unauthorized');
    }

    const order = req.body;
    console.log('Processing order webhook:', order.name);
    
    // Find or create user
    const user = await findOrCreateUser(order.customer);
    
    // Find or create student profile
    const student = await findOrCreateStudent(user);

    // Process each line item that represents a class plan
    for (const lineItem of order.line_items) {
      const plan = await findPlanByShopifyId(lineItem.product_id, lineItem.variant_id);
      
      if (!plan) {
        console.log(`No plan found for product ${lineItem.product_id}, skipping...`);
        continue;
      }

      // Create plan purchase record
      const { data: purchase, error: purchaseError } = await supabase
        .from('plan_purchases')
        .insert({
          shopify_order_id: order.id.toString(),
          shopify_order_number: order.order_number?.toString(),
          user_id: user.id,
          student_id: student.id,
          plan_id: plan.id,
          quantity: lineItem.quantity,
          total_paid: parseFloat(lineItem.price) * lineItem.quantity,
          purchased_at: new Date(order.created_at).toISOString(),
          metadata: {
            order_name: order.name,
            line_item_id: lineItem.id,
            variant_title: lineItem.variant_title,
            product_title: lineItem.title,
            customer_email: order.customer.email,
            customer_name: `${order.customer.first_name} ${order.customer.last_name}`
          },
          processed_at: new Date().toISOString()
        })
        .select()
        .single();

      if (purchaseError) {
        console.error('Error creating purchase:', purchaseError);
        continue;
      }

      // Create student plan (active credit balance)
      try {
        await createStudentPlan(purchase, student, plan);
        console.log(`✅ Created student plan for purchase ${purchase.id}`);
      } catch (error) {
        console.error('Error creating student plan:', error);
      }
    }

    console.log(`✅ Order processed: ${order.name} for ${order.customer.email}`);
    res.status(200).send('OK');
  } catch (error) {
    console.error('Order webhook error:', error);
    res.status(500).send('Internal server error');
  }
});

// Webhook Handler: Order Cancellation/Refund
router.post('/orders/cancelled', async (req, res) => {
  try {
    if (!verifyShopifyWebhook(req)) {
      console.error('Order cancellation webhook HMAC verification failed');
      return res.status(401).send('Unauthorized');
    }

    const order = req.body;
    console.log('Processing order cancellation webhook:', order.name);
    
    // Find all purchases for this order
    const { data: purchases } = await supabase
      .from('plan_purchases')
      .select('*, student_plans(*)')
      .eq('shopify_order_id', order.id.toString());

    for (const purchase of purchases || []) {
      for (const studentPlan of purchase.student_plans || []) {
        // Mark student plan as expired (cancelled)
        await supabase
          .from('student_plans')
          .update({
            status: 'expired',
            updated_at: new Date().toISOString()
          })
          .eq('id', studentPlan.id);

        // Cancel any active bookings using this plan
        const { data: activeBookings } = await supabase
          .from('bookings')
          .select('*')
          .eq('student_plan_id', studentPlan.id)
          .eq('status', 'active');

        for (const booking of activeBookings || []) {
          await supabase
            .from('bookings')
            .update({
              status: 'cancelled',
              cancelled_at: new Date().toISOString(),
              cancellation_reason: 'Order refunded',
              credit_refunded: true
            })
            .eq('id', booking.id);

          // Update session spots
          await updateSessionSpots(booking.session_id);

          // Create refund credit transaction
          await createCreditTransaction({
            student_plan_id: studentPlan.id,
            transaction_type: 'refund',
            amount: 1,
            reference_id: booking.id,
            reference_type: 'cancellation',
            description: `Booking cancelled due to order refund`
          });
        }

        console.log(`✅ Cancelled student plan ${studentPlan.id} due to order refund`);
      }
    }

    console.log(`✅ Order cancellation processed: ${order.name}`);
    res.status(200).send('OK');
  } catch (error) {
    console.error('Order cancellation webhook error:', error);
    res.status(500).send('Internal server error');
  }
});

// Webhook Handler: Product Updates (Plan Updates)
router.post('/products', async (req, res) => {
  try {
    if (!verifyShopifyWebhook(req)) {
      console.error('Product webhook HMAC verification failed');
      return res.status(401).send('Unauthorized');
    }

    const product = req.body;
    console.log('Processing product webhook:', product.title);
    
    // Update plan information if it exists
    for (const variant of product.variants || []) {
      const { error } = await supabase
        .from('plans')
        .update({
          name: product.title,
          price: parseFloat(variant.price),
          updated_at: new Date().toISOString()
        })
        .eq('shopify_product_id', product.id.toString())
        .eq('shopify_variant_id', variant.id.toString());

      if (error && error.code !== 'PGRST116') { // Ignore if no rows affected
        console.error('Error updating plan:', error);
      }
    }

    console.log(`✅ Product updated: ${product.title}`);
    res.status(200).send('OK');
  } catch (error) {
    console.error('Product webhook error:', error);
    res.status(500).send('Internal server error');
  }
});

// Maintenance endpoint: Expire old plans
router.post('/maintenance/expire-plans', async (req, res) => {
  try {
    await expireOldPlans();
    res.status(200).json({ success: true, message: 'Plan expiration check completed' });
  } catch (error) {
    console.error('Plan expiration error:', error);
    res.status(500).send('Internal server error');
  }
});

// Maintenance endpoint: Update session spots
router.post('/maintenance/update-spots', async (req, res) => {
  try {
    // Update spots for all sessions
    const { data: sessions } = await supabase
      .from('sessions')
      .select('id');

    for (const session of sessions || []) {
      await updateSessionSpots(session.id);
    }

    res.status(200).json({ success: true, message: 'Session spots updated' });
  } catch (error) {
    console.error('Session spots update error:', error);
    res.status(500).send('Internal server error');
  }
});

module.exports = router; 