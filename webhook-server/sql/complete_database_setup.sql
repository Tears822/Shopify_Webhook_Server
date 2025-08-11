-- Complete Database Setup for Fitness Class Booking System
-- Run this entire file in your Supabase SQL editor

-- =============================================================================
-- SCHEMA CREATION
-- =============================================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create custom types
CREATE TYPE user_role AS ENUM ('admin', 'instructor', 'user');
CREATE TYPE fitness_level AS ENUM ('beginner', 'intermediate', 'advanced');
CREATE TYPE booking_status AS ENUM ('active', 'cancelled', 'no_show', 'completed');
CREATE TYPE session_status AS ENUM ('scheduled', 'completed', 'cancelled');
CREATE TYPE plan_status AS ENUM ('active', 'expired', 'cancelled');
CREATE TYPE transaction_type AS ENUM ('credit', 'debit', 'refund', 'adjustment');
CREATE TYPE attendance_status AS ENUM ('present', 'absent', 'late');

-- =============================================================================
-- CORE TABLES
-- =============================================================================

-- Users table (main user accounts)
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    shopify_customer_id VARCHAR(255) UNIQUE,
    email VARCHAR(255) UNIQUE NOT NULL,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    phone_number VARCHAR(20),
    role user_role DEFAULT 'user',
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Students table (fitness program participants)
CREATE TABLE students (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    full_name VARCHAR(200) NOT NULL,
    birthdate DATE,
    phone_number VARCHAR(20),
    emergency_contact_name VARCHAR(100),
    emergency_contact_phone VARCHAR(20),
    disclaimer_signed BOOLEAN DEFAULT false,
    fitness_level fitness_level DEFAULT 'beginner',
    medical_conditions TEXT,
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Instructors table
CREATE TABLE instructors (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    bio TEXT,
    specialties TEXT[],
    certifications TEXT[],
    hourly_rate DECIMAL(10,2),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Class types table
CREATE TABLE class_types (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(100) NOT NULL,
    description TEXT,
    duration_minutes INTEGER NOT NULL DEFAULT 60,
    intensity_level INTEGER CHECK (intensity_level BETWEEN 1 AND 5),
    max_capacity INTEGER DEFAULT 20,
    color_code VARCHAR(7) DEFAULT '#3B82F6',
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Rooms table
CREATE TABLE rooms (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(100) NOT NULL,
    capacity INTEGER NOT NULL,
    equipment TEXT[],
    location VARCHAR(200),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Plans table (class packages/memberships)
CREATE TABLE plans (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    shopify_product_id VARCHAR(255),
    shopify_variant_id VARCHAR(255),
    name VARCHAR(100) NOT NULL,
    description TEXT,
    credits INTEGER NOT NULL DEFAULT 1,
    duration_days INTEGER NOT NULL DEFAULT 30,
    price DECIMAL(10,2) NOT NULL,
    is_unlimited BOOLEAN DEFAULT false,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(shopify_product_id, shopify_variant_id)
);

-- Classes table (class templates)
CREATE TABLE classes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(100) NOT NULL,
    description TEXT,
    class_type_id UUID REFERENCES class_types(id),
    room_id UUID REFERENCES rooms(id),
    duration_minutes INTEGER NOT NULL DEFAULT 60,
    max_capacity INTEGER DEFAULT 20,
    booking_cutoff_minutes INTEGER DEFAULT 5,
    cancellation_cutoff_hours INTEGER DEFAULT 2,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Sessions table (scheduled class instances)
CREATE TABLE sessions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    class_id UUID REFERENCES classes(id) ON DELETE CASCADE,
    instructor_id UUID REFERENCES instructors(id),
    session_date DATE NOT NULL,
    session_time TIME NOT NULL,
    duration_minutes INTEGER NOT NULL DEFAULT 60,
    capacity INTEGER NOT NULL DEFAULT 20,
    spots_taken INTEGER DEFAULT 0,
    spots_left INTEGER DEFAULT 20,
    status session_status DEFAULT 'scheduled',
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Plan purchases table (purchase records)
CREATE TABLE plan_purchases (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    shopify_order_id VARCHAR(255),
    shopify_order_number VARCHAR(255),
    user_id UUID REFERENCES users(id),
    student_id UUID REFERENCES students(id),
    plan_id UUID REFERENCES plans(id),
    quantity INTEGER NOT NULL DEFAULT 1,
    total_paid DECIMAL(10,2) NOT NULL,
    purchased_at TIMESTAMP WITH TIME ZONE NOT NULL,
    metadata JSONB,
    processed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Student plans table (active plan instances)
CREATE TABLE student_plans (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    student_id UUID REFERENCES students(id) ON DELETE CASCADE,
    plan_id UUID REFERENCES plans(id),
    purchase_id UUID REFERENCES plan_purchases(id),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    initial_credits INTEGER NOT NULL,
    remaining_credits INTEGER NOT NULL,
    is_unlimited BOOLEAN DEFAULT false,
    status plan_status DEFAULT 'active',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Bookings table
CREATE TABLE bookings (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    student_id UUID REFERENCES students(id) ON DELETE CASCADE,
    session_id UUID REFERENCES sessions(id) ON DELETE CASCADE,
    student_plan_id UUID REFERENCES student_plans(id),
    status booking_status DEFAULT 'active',
    booking_time TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    cancelled_at TIMESTAMP WITH TIME ZONE,
    cancellation_reason TEXT,
    credit_refunded BOOLEAN DEFAULT false,
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(student_id, session_id)
);

-- Credit transactions table
CREATE TABLE credit_transactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    student_plan_id UUID REFERENCES student_plans(id) ON DELETE CASCADE,
    transaction_type transaction_type NOT NULL,
    amount INTEGER NOT NULL,
    balance_before INTEGER NOT NULL DEFAULT 0,
    balance_after INTEGER NOT NULL DEFAULT 0,
    reference_id UUID,
    reference_type VARCHAR(50),
    description TEXT,
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Attendance table
CREATE TABLE attendance (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    booking_id UUID REFERENCES bookings(id) ON DELETE CASCADE,
    session_id UUID REFERENCES sessions(id) ON DELETE CASCADE,
    student_id UUID REFERENCES students(id) ON DELETE CASCADE,
    status attendance_status NOT NULL,
    check_in_time TIMESTAMP WITH TIME ZONE,
    notes TEXT,
    recorded_by UUID REFERENCES users(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(booking_id)
);

-- Waitlists table
CREATE TABLE waitlists (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    student_id UUID REFERENCES students(id) ON DELETE CASCADE,
    session_id UUID REFERENCES sessions(id) ON DELETE CASCADE,
    position INTEGER,
    added_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    notified_at TIMESTAMP WITH TIME ZONE,
    status VARCHAR(20) DEFAULT 'waiting',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(student_id, session_id)
);

-- Instructor availability table
CREATE TABLE instructor_availability (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    instructor_id UUID REFERENCES instructors(id) ON DELETE CASCADE,
    day_of_week INTEGER CHECK (day_of_week BETWEEN 0 AND 6),
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    is_available BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Instructor requests table
CREATE TABLE instructor_requests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    student_id UUID REFERENCES students(id) ON DELETE CASCADE,
    instructor_id UUID REFERENCES instructors(id) ON DELETE CASCADE,
    session_id UUID REFERENCES sessions(id) ON DELETE CASCADE,
    requested_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    status VARCHAR(20) DEFAULT 'pending',
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- =============================================================================
-- INDEXES FOR PERFORMANCE
-- =============================================================================

-- Users indexes
CREATE INDEX idx_users_shopify_customer_id ON users(shopify_customer_id);
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_role ON users(role);

-- Students indexes
CREATE INDEX idx_students_user_id ON students(user_id);
CREATE INDEX idx_students_full_name ON students(full_name);

-- Sessions indexes
CREATE INDEX idx_sessions_date ON sessions(session_date);
CREATE INDEX idx_sessions_class_id ON sessions(class_id);
CREATE INDEX idx_sessions_instructor_id ON sessions(instructor_id);
CREATE INDEX idx_sessions_status ON sessions(status);
CREATE INDEX idx_sessions_date_time ON sessions(session_date, session_time);

-- Bookings indexes
CREATE INDEX idx_bookings_student_id ON bookings(student_id);
CREATE INDEX idx_bookings_session_id ON bookings(session_id);
CREATE INDEX idx_bookings_status ON bookings(status);
CREATE INDEX idx_bookings_student_session ON bookings(student_id, session_id);

-- Student plans indexes
CREATE INDEX idx_student_plans_student_id ON student_plans(student_id);
CREATE INDEX idx_student_plans_status ON student_plans(status);
CREATE INDEX idx_student_plans_end_date ON student_plans(end_date);

-- Credit transactions indexes
CREATE INDEX idx_credit_transactions_student_plan_id ON credit_transactions(student_plan_id);
CREATE INDEX idx_credit_transactions_created_at ON credit_transactions(created_at);

-- Plans indexes
CREATE INDEX idx_plans_shopify_product_id ON plans(shopify_product_id);
CREATE INDEX idx_plans_shopify_variant_id ON plans(shopify_variant_id);
CREATE INDEX idx_plans_is_active ON plans(is_active);

-- =============================================================================
-- DATABASE FUNCTIONS
-- =============================================================================

-- Function to validate booking eligibility
CREATE OR REPLACE FUNCTION validate_booking(
  p_student_id UUID,
  p_session_id UUID,
  p_student_plan_id UUID
) RETURNS JSONB AS $$
DECLARE
  v_session RECORD;
  v_student_plan RECORD;
  v_existing_booking UUID;
  v_booking_cutoff TIMESTAMP;
  v_result JSONB;
BEGIN
  -- Get session details
  SELECT s.*, c.name as class_name, c.booking_cutoff_minutes
  INTO v_session
  FROM sessions s
  JOIN classes c ON s.class_id = c.id
  WHERE s.id = p_session_id AND s.status = 'scheduled';
  
  IF NOT FOUND THEN
    RETURN jsonb_build_object('valid', false, 'error', 'Session not found or not available');
  END IF;
  
  -- Check if session is full
  IF v_session.spots_left <= 0 THEN
    RETURN jsonb_build_object('valid', false, 'error', 'Session is full');
  END IF;
  
  -- Check booking cutoff time
  v_booking_cutoff := (v_session.session_date::timestamp + v_session.session_time::time) - 
                     (COALESCE(v_session.booking_cutoff_minutes, 5) || ' minutes')::interval;
  
  IF NOW() > v_booking_cutoff THEN
    RETURN jsonb_build_object('valid', false, 'error', 'Booking cutoff time has passed');
  END IF;
  
  -- Check if student already has an active booking for this session
  SELECT id INTO v_existing_booking
  FROM bookings 
  WHERE student_id = p_student_id 
    AND session_id = p_session_id 
    AND status = 'active';
    
  IF FOUND THEN
    RETURN jsonb_build_object('valid', false, 'error', 'Already booked for this session');
  END IF;
  
  -- Get student plan details
  SELECT * INTO v_student_plan
  FROM student_plans
  WHERE id = p_student_plan_id 
    AND student_id = p_student_id 
    AND status = 'active'
    AND end_date >= CURRENT_DATE;
    
  IF NOT FOUND THEN
    RETURN jsonb_build_object('valid', false, 'error', 'Invalid or expired plan');
  END IF;
  
  -- Check if student has enough credits
  IF NOT v_student_plan.is_unlimited AND v_student_plan.remaining_credits < 1 THEN
    RETURN jsonb_build_object('valid', false, 'error', 'Insufficient credits');
  END IF;
  
  -- All validations passed
  RETURN jsonb_build_object(
    'valid', true, 
    'session', row_to_json(v_session),
    'student_plan', row_to_json(v_student_plan)
  );
END;
$$ LANGUAGE plpgsql;

-- Function to process a booking
CREATE OR REPLACE FUNCTION process_booking(
  p_student_id UUID,
  p_session_id UUID,
  p_student_plan_id UUID
) RETURNS JSONB AS $$
DECLARE
  v_validation JSONB;
  v_booking_id UUID;
  v_student_plan RECORD;
BEGIN
  -- Validate booking first
  v_validation := validate_booking(p_student_id, p_session_id, p_student_plan_id);
  
  IF NOT (v_validation->>'valid')::boolean THEN
    RETURN v_validation;
  END IF;
  
  -- Get student plan for credit deduction
  SELECT * INTO v_student_plan
  FROM student_plans
  WHERE id = p_student_plan_id;
  
  -- Create the booking
  INSERT INTO bookings (
    student_id,
    session_id,
    student_plan_id,
    status,
    booking_time
  ) VALUES (
    p_student_id,
    p_session_id,
    p_student_plan_id,
    'active',
    NOW()
  ) RETURNING id INTO v_booking_id;
  
  -- Deduct credit if not unlimited plan
  IF NOT v_student_plan.is_unlimited THEN
    -- Create credit transaction
    INSERT INTO credit_transactions (
      student_plan_id,
      transaction_type,
      amount,
      balance_before,
      balance_after,
      reference_id,
      reference_type,
      description
    ) VALUES (
      p_student_plan_id,
      'debit',
      1,
      v_student_plan.remaining_credits,
      v_student_plan.remaining_credits - 1,
      v_booking_id,
      'booking',
      'Class booking credit deduction'
    );
    
    -- Update student plan balance
    UPDATE student_plans
    SET remaining_credits = remaining_credits - 1,
        updated_at = NOW()
    WHERE id = p_student_plan_id;
  END IF;
  
  -- Update session spots
  UPDATE sessions
  SET spots_taken = spots_taken + 1,
      spots_left = spots_left - 1,
      updated_at = NOW()
  WHERE id = p_session_id;
  
  RETURN jsonb_build_object(
    'success', true,
    'booking_id', v_booking_id,
    'message', 'Booking created successfully'
  );
END;
$$ LANGUAGE plpgsql;

-- Function to cancel a booking
CREATE OR REPLACE FUNCTION cancel_booking(
  p_booking_id UUID,
  p_student_id UUID
) RETURNS JSONB AS $$
DECLARE
  v_booking RECORD;
  v_session RECORD;
  v_student_plan RECORD;
  v_cancellation_cutoff TIMESTAMP;
  v_refund_credit BOOLEAN := false;
BEGIN
  -- Get booking details with session info
  SELECT b.*, s.session_date, s.session_time, c.cancellation_cutoff_hours
  INTO v_booking
  FROM bookings b
  JOIN sessions s ON b.session_id = s.id
  JOIN classes c ON s.class_id = c.id
  WHERE b.id = p_booking_id 
    AND b.student_id = p_student_id 
    AND b.status = 'active';
    
  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'error', 'Booking not found or already cancelled');
  END IF;
  
  -- Check cancellation cutoff time
  v_cancellation_cutoff := (v_booking.session_date::timestamp + v_booking.session_time::time) - 
                          (COALESCE(v_booking.cancellation_cutoff_hours, 2) || ' hours')::interval;
  
  -- Determine if credit should be refunded
  IF NOW() <= v_cancellation_cutoff THEN
    v_refund_credit := true;
  END IF;
  
  -- Get student plan details
  SELECT * INTO v_student_plan
  FROM student_plans
  WHERE id = v_booking.student_plan_id;
  
  -- Cancel the booking
  UPDATE bookings
  SET status = 'cancelled',
      cancelled_at = NOW(),
      cancellation_reason = 'Cancelled by customer',
      credit_refunded = v_refund_credit,
      updated_at = NOW()
  WHERE id = p_booking_id;
  
  -- Refund credit if within cancellation window and not unlimited plan
  IF v_refund_credit AND NOT v_student_plan.is_unlimited THEN
    -- Create refund credit transaction
    INSERT INTO credit_transactions (
      student_plan_id,
      transaction_type,
      amount,
      balance_before,
      balance_after,
      reference_id,
      reference_type,
      description
    ) VALUES (
      v_booking.student_plan_id,
      'refund',
      1,
      v_student_plan.remaining_credits,
      v_student_plan.remaining_credits + 1,
      p_booking_id,
      'cancellation',
      'Credit refund for cancelled booking'
    );
    
    -- Update student plan balance
    UPDATE student_plans
    SET remaining_credits = remaining_credits + 1,
        updated_at = NOW()
    WHERE id = v_booking.student_plan_id;
  END IF;
  
  -- Update session spots
  UPDATE sessions
  SET spots_taken = spots_taken - 1,
      spots_left = spots_left + 1,
      updated_at = NOW()
  WHERE id = v_booking.session_id;
  
  RETURN jsonb_build_object(
    'success', true,
    'refunded', v_refund_credit,
    'message', CASE 
      WHEN v_refund_credit THEN 'Booking cancelled and credit refunded'
      ELSE 'Booking cancelled (no refund - too close to session time)'
    END
  );
END;
$$ LANGUAGE plpgsql;

-- Function to check and expire old plans (run daily)
CREATE OR REPLACE FUNCTION expire_old_plans() RETURNS JSONB AS $$
DECLARE
  v_expired_count INTEGER := 0;
  v_plan RECORD;
BEGIN
  -- Find and expire all plans that have passed their end date
  FOR v_plan IN 
    SELECT * FROM student_plans 
    WHERE status = 'active' AND end_date < CURRENT_DATE
  LOOP
    -- Update plan status
    UPDATE student_plans
    SET status = 'expired',
        updated_at = NOW()
    WHERE id = v_plan.id;
    
    -- Create expiration transaction if there are remaining credits
    IF v_plan.remaining_credits > 0 AND NOT v_plan.is_unlimited THEN
      INSERT INTO credit_transactions (
        student_plan_id,
        transaction_type,
        amount,
        balance_before,
        balance_after,
        reference_type,
        description
      ) VALUES (
        v_plan.id,
        'adjustment',
        -v_plan.remaining_credits,
        v_plan.remaining_credits,
        0,
        'expiration',
        'Plan expired - credits forfeited'
      );
      
      -- Zero out remaining credits
      UPDATE student_plans
      SET remaining_credits = 0
      WHERE id = v_plan.id;
    END IF;
    
    v_expired_count := v_expired_count + 1;
  END LOOP;
  
  RETURN jsonb_build_object(
    'success', true,
    'expired_count', v_expired_count,
    'message', format('Expired %s plans', v_expired_count)
  );
END;
$$ LANGUAGE plpgsql;

-- Function to update session spots (maintenance)
CREATE OR REPLACE FUNCTION update_all_session_spots() RETURNS JSONB AS $$
DECLARE
  v_session RECORD;
  v_updated_count INTEGER := 0;
BEGIN
  FOR v_session IN SELECT id, capacity FROM sessions WHERE status = 'scheduled'
  LOOP
    -- Count active bookings for this session
    UPDATE sessions
    SET spots_taken = (
      SELECT COUNT(*) FROM bookings 
      WHERE session_id = v_session.id AND status = 'active'
    ),
    spots_left = v_session.capacity - (
      SELECT COUNT(*) FROM bookings 
      WHERE session_id = v_session.id AND status = 'active'
    ),
    updated_at = NOW()
    WHERE id = v_session.id;
    
    v_updated_count := v_updated_count + 1;
  END LOOP;
  
  RETURN jsonb_build_object(
    'success', true,
    'updated_count', v_updated_count,
    'message', format('Updated spots for %s sessions', v_updated_count)
  );
END;
$$ LANGUAGE plpgsql;

-- Trigger to automatically update session spots when bookings change
CREATE OR REPLACE FUNCTION trigger_update_session_spots()
RETURNS TRIGGER AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    -- New booking created
    UPDATE sessions 
    SET spots_taken = spots_taken + 1,
        spots_left = spots_left - 1,
        updated_at = NOW()
    WHERE id = NEW.session_id;
    RETURN NEW;
  ELSIF TG_OP = 'UPDATE' THEN
    -- Booking status changed
    IF OLD.status = 'active' AND NEW.status != 'active' THEN
      -- Booking was cancelled or changed to inactive
      UPDATE sessions 
      SET spots_taken = spots_taken - 1,
          spots_left = spots_left + 1,
          updated_at = NOW()
      WHERE id = NEW.session_id;
    ELSIF OLD.status != 'active' AND NEW.status = 'active' THEN
      -- Booking was reactivated
      UPDATE sessions 
      SET spots_taken = spots_taken + 1,
          spots_left = spots_left - 1,
          updated_at = NOW()
      WHERE id = NEW.session_id;
    END IF;
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    -- Booking deleted
    IF OLD.status = 'active' THEN
      UPDATE sessions 
      SET spots_taken = spots_taken - 1,
          spots_left = spots_left + 1,
          updated_at = NOW()
      WHERE id = OLD.session_id;
    END IF;
    RETURN OLD;
  END IF;
  RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Create the trigger
DROP TRIGGER IF EXISTS booking_spots_update_trigger ON bookings;
CREATE TRIGGER booking_spots_update_trigger
  AFTER INSERT OR UPDATE OR DELETE ON bookings
  FOR EACH ROW EXECUTE FUNCTION trigger_update_session_spots();

-- =============================================================================
-- VIEWS FOR EASY DATA ACCESS
-- =============================================================================

-- View for session availability with class details
CREATE OR REPLACE VIEW session_availability AS
SELECT 
  s.id,
  s.session_date,
  s.session_time,
  s.duration_minutes,
  s.capacity,
  s.spots_taken,
  s.spots_left,
  s.status,
  c.name as class_name,
  c.description as class_description,
  ct.name as class_type_name,
  ct.intensity_level,
  ct.color_code,
  r.name as room_name,
  i.id as instructor_id,
  u.first_name as instructor_first_name,
  u.last_name as instructor_last_name
FROM sessions s
JOIN classes c ON s.class_id = c.id
JOIN class_types ct ON c.class_type_id = ct.id
LEFT JOIN rooms r ON c.room_id = r.id
JOIN instructors i ON s.instructor_id = i.id
JOIN users u ON i.user_id = u.id
WHERE s.status = 'scheduled'
ORDER BY s.session_date, s.session_time;

-- View for student bookings with full details
CREATE OR REPLACE VIEW student_bookings_detailed AS
SELECT 
  b.id as booking_id,
  b.status as booking_status,
  b.booking_time,
  b.cancelled_at,
  b.credit_refunded,
  s.session_date,
  s.session_time,
  s.duration_minutes,
  c.name as class_name,
  c.description as class_description,
  ct.name as class_type_name,
  ct.intensity_level,
  r.name as room_name,
  inst.id as instructor_id,
  u.first_name as instructor_first_name,
  u.last_name as instructor_last_name,
  st.id as student_id,
  st.full_name as student_name,
  sp.id as student_plan_id,
  p.name as plan_name
FROM bookings b
JOIN sessions s ON b.session_id = s.id
JOIN classes c ON s.class_id = c.id
JOIN class_types ct ON c.class_type_id = ct.id
LEFT JOIN rooms r ON c.room_id = r.id
JOIN instructors inst ON s.instructor_id = inst.id
JOIN users u ON inst.user_id = u.id
JOIN students st ON b.student_id = st.id
JOIN student_plans sp ON b.student_plan_id = sp.id
JOIN plans p ON sp.plan_id = p.id
ORDER BY s.session_date DESC, s.session_time DESC;

-- =============================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- =============================================================================

-- Enable RLS on key tables
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE students ENABLE ROW LEVEL SECURITY;
ALTER TABLE bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE student_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE credit_transactions ENABLE ROW LEVEL SECURITY;

-- Policy for users to see their own data
CREATE POLICY "Users can view own profile" ON users
  FOR SELECT USING (auth.uid()::text = id::text);

-- Policy for students to see their own data
CREATE POLICY "Students can view own profile" ON students
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM users 
      WHERE users.id = students.user_id 
      AND auth.uid()::text = users.id::text
    )
  );

-- Policy for bookings - students can see their own bookings
CREATE POLICY "Students can view own bookings" ON bookings
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM students 
      JOIN users ON students.user_id = users.id
      WHERE students.id = bookings.student_id 
      AND auth.uid()::text = users.id::text
    )
  );

-- Policy for student plans - students can see their own plans
CREATE POLICY "Students can view own plans" ON student_plans
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM students 
      JOIN users ON students.user_id = users.id
      WHERE students.id = student_plans.student_id 
      AND auth.uid()::text = users.id::text
    )
  );

-- Policy for credit transactions - students can see their own transactions
CREATE POLICY "Students can view own transactions" ON credit_transactions
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM student_plans sp
      JOIN students s ON sp.student_id = s.id
      JOIN users u ON s.user_id = u.id
      WHERE sp.id = credit_transactions.student_plan_id 
      AND auth.uid()::text = u.id::text
    )
  );

-- =============================================================================
-- SAMPLE DATA FOR TESTING
-- =============================================================================

-- Insert sample class types
INSERT INTO class_types (name, description, duration_minutes, intensity_level, max_capacity, color_code) VALUES
('Yoga', 'Relaxing yoga sessions for all levels', 60, 2, 15, '#10B981'),
('HIIT', 'High Intensity Interval Training', 45, 5, 12, '#EF4444'),
('Pilates', 'Core strengthening and flexibility', 50, 3, 10, '#8B5CF6'),
('Spin', 'Indoor cycling workout', 45, 4, 20, '#F59E0B'),
('Strength Training', 'Weight lifting and resistance training', 60, 4, 8, '#6B7280');

-- Insert sample rooms
INSERT INTO rooms (name, capacity, equipment, location) VALUES
('Studio A', 20, '{"mats", "blocks", "straps"}', 'Ground Floor'),
('Studio B', 15, '{"reformers", "balls"}', 'Ground Floor'), 
('Gym', 25, '{"weights", "machines", "benches"}', 'Second Floor'),
('Spin Room', 20, '{"spin bikes", "sound system"}', 'Ground Floor');

-- Insert sample plans
INSERT INTO plans (name, description, credits, duration_days, price, is_unlimited) VALUES
('5 Class Pack', 'Perfect for trying out our classes', 5, 30, 75.00, false),
('10 Class Pack', 'Most popular option', 10, 30, 140.00, false),
('20 Class Pack', 'Best value for regular attendees', 20, 60, 260.00, false),
('Unlimited Monthly', 'Unlimited classes for one month', 999, 30, 199.00, true);

-- Success message
SELECT 'Database setup completed successfully! You can now run your webhook server and extension.' as message; 