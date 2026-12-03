
import { Op } from 'sequelize';

import {
    Ingredient,
    IngredientAlias
} from '../models/index.js';

const findById = (id, transaction) => {
    return Ingredient.findByPk(id, {
        transaction
    });
};

const findByCanonicalName = (
    canonicalName,
    transaction
) => {
    return Ingredient.findOne({
        where: { canonicalName },
        transaction
    });
};

const findByAlias = async (
    aliasName,
    transaction
) => {
    const alias = await IngredientAlias.findOne({
        where: { aliasName },
        include: [
            {
                model: Ingredient,
                as: 'ingredient',
                required: true
            }
        ],
        transaction
    });

    return alias?.ingredient ?? null;
};

const findAliasesByIngredientId = (
    ingredientId,
    transaction
) => {
    return IngredientAlias.findAll({
        where: { ingredientId },
        order: [['aliasName', 'ASC']],
        transaction
    });
};

const findAllWithAliases = (transaction) => {
    return Ingredient.findAll({
        attributes: ['id', 'canonicalName'],
        include: [
            {
                model: IngredientAlias,
                as: 'aliases',
                attributes: ['id', 'aliasName'],
                required: false
            }
        ],
        order: [['canonicalName', 'ASC']],
        transaction
    });
};

const search = (
    query,
    limit = 20,
    transaction
) => {
    return Ingredient.findAll({
        where: {
            canonicalName: {
                [Op.substring]: query
            }
        },
        order: [['canonicalName', 'ASC']],
        limit,
        transaction
    });
};

const create = (data, transaction) => {
    return Ingredient.create(data, {
        transaction
    });
};

const createAlias = (
    ingredientId,
    aliasName,
    transaction
) => {
    return IngredientAlias.create(
        {
            ingredientId,
            aliasName
        },
        { transaction }
    );
};

export default {
    findById,
    findByCanonicalName,
    findByAlias,
    findAliasesByIngredientId,
    findAllWithAliases,
    search,
    create,
    createAlias
};
