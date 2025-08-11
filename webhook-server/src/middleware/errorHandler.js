const errorHandler = (err, req, res, next) => {
  console.error('Webhook Server Error:', err);

  // Default error
  let error = {
    message: err.message || 'Internal Server Error',
    status: err.status || 500
  };

  // Handle specific error types
  if (err.name === 'ValidationError') {
    error.status = 400;
    error.message = 'Validation Error';
  }

  if (err.name === 'UnauthorizedError') {
    error.status = 401;
    error.message = 'Unauthorized';
  }

  // Send error response
  res.status(error.status).json({
    error: error.message,
    timestamp: new Date().toISOString(),
    path: req.originalUrl
  });
};

module.exports = { errorHandler }; 