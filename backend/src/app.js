
import express from 'express';
import cors from 'cors';

import healthRoutes from './routes/health.routes.js';
import authRoutes from './routes/auth.routes.js';
import workspaceRoutes from './routes/workspace.routes.js';
import householdRoutes from './routes/household.routes.js';
import pantryRoutes from './routes/pantry.routes.js';
import productsRoutes from './routes/products.routes.js';
import recipeRoutes from './routes/recipe.routes.js';
import shoppingRoutes from './routes/shopping.routes.js';
import notificationRoutes from './routes/notification.routes.js';

import notFound from './middleware/notFound.middleware.js';
import errorHandler from './middleware/error.middleware.js';

const app = express();

app.disable('x-powered-by');

app.use(cors());

app.use(express.json({
    limit: '1mb'
}));

app.use(express.urlencoded({
    extended: true,
    limit: '1mb'
}));

app.use('/api/health', healthRoutes);
app.use('/api/auth', authRoutes);
app.use('/api/workspaces', workspaceRoutes);
app.use('/api/households', householdRoutes);
app.use('/api/pantry', pantryRoutes);
app.use('/api/products', productsRoutes);
app.use('/api/recipes', recipeRoutes);
app.use('/api/shopping', shoppingRoutes);
app.use('/api/notifications', notificationRoutes);


app.use(notFound);
app.use(errorHandler);

export default app;