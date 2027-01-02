require('dotenv').config();
const express = require('express');
const cors = require('cors');

const inventoryRoutes = require('./routes/inventory');
const sellRoutes = require('./routes/sell');
const donateRoutes = require('./routes/donate');
const charityInventoryRoutes = require('./routes/charity_inventory');

const app = express();
app.use(cors());
app.use(express.json());

app.get('/', (req, res) => res.json({ app: 'SapuHabis! API', status: 'ok' }));

app.use('/api/inventory', inventoryRoutes);
app.use('/api/sell', sellRoutes);
app.use('/api/donate', donateRoutes);
app.use('/api/charity/inventory', charityInventoryRoutes);

// 404
app.use((req, res) => res.status(404).json({ error: 'Route not found' }));

// Central error handler
app.use((err, req, res, next) => {
  console.error(err);
  res.status(500).json({ error: 'Internal server error' });
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => console.log(`SapuHabis! API running on port ${PORT}`));