
import pantryService from '../services/pantry.service.js';

const createPantryItem = async (req, res) => {
    const data = await pantryService.createPantryItem(
        req.auth.userId,
        req.workspace.id,
        req.validated.body
    );

    return res.status(
        data.createdItem ? 201 : 200
    ).json({
        success: true,
        message: data.createdItem
            ? 'Pantry item created successfully'
            : 'Stock added to existing pantry item successfully',
        data
    });
};

const getPantryItems = async (req, res) => {
    const data = await pantryService.getPantryItems(
        req.auth.userId,
        req.workspace.id,
        req.validated.query
    );

    return res.status(200).json({
        success: true,
        message: 'Pantry items retrieved successfully',
        data
    });
};

const getPantryItem = async (req, res) => {
    const data = await pantryService.getPantryItem(
        req.auth.userId,
        req.workspace.id,
        req.validated.params.itemId
    );

    return res.status(200).json({
        success: true,
        message: 'Pantry item retrieved successfully',
        data
    });
};

const addPantryBatch = async (req, res) => {
    const data = await pantryService.addPantryBatch(
        req.auth.userId,
        req.workspace.id,
        req.validated.params.itemId,
        req.validated.body
    );

    return res.status(201).json({
        success: true,
        message: 'Pantry stock added successfully',
        data
    });
};

const consumePantryQuantity = async (req, res) => {
    const data =
        await pantryService.consumePantryQuantity(
            req.auth.userId,
            req.workspace.id,
            req.validated.params.itemId,
            req.validated.body
        );

    return res.status(200).json({
        success: true,
        message: 'Pantry quantity reduced successfully',
        data
    });
};

const updatePantryBatch = async (req, res) => {
    const data = await pantryService.updatePantryBatch(
        req.auth.userId,
        req.workspace.id,
        req.validated.params.itemId,
        req.validated.params.batchId,
        req.validated.body
    );

    return res.status(200).json({
        success: true,
        message: 'Pantry batch updated successfully',
        data
    });
};

const deletePantryBatch = async (req, res) => {
    const data = await pantryService.deletePantryBatch(
        req.auth.userId,
        req.workspace.id,
        req.validated.params.itemId,
        req.validated.params.batchId
    );

    return res.status(200).json({
        success: true,
        message: 'Pantry batch deleted successfully',
        data
    });
};

const updatePantryItem = async (req, res) => {
    const data = await pantryService.updatePantryItem(
        req.auth.userId,
        req.workspace.id,
        req.validated.params.itemId,
        req.validated.body
    );

    return res.status(200).json({
        success: true,
        message: 'Pantry item updated successfully',
        data
    });
};

const deletePantryItem = async (req, res) => {
    const data = await pantryService.deletePantryItem(
        req.auth.userId,
        req.workspace.id,
        req.validated.params.itemId,
        req.validated.body
    );

    return res.status(200).json({
        success: true,
        message: 'Pantry item deleted successfully',
        data
    });
};

export default {
    createPantryItem,
    getPantryItems,
    getPantryItem,
    addPantryBatch,
    consumePantryQuantity,
    updatePantryBatch,
    deletePantryBatch,
    updatePantryItem,
    deletePantryItem
};

