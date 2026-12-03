
import { Op } from 'sequelize';

import {
    RecipeMetadata
} from '../models/index.js';

const normalizeIds = (ids) => {
    return [
        ...new Set(
            (ids ?? [])
                .map((id) => String(id ?? '').trim())
                .filter((id) => /^\d{1,32}$/.test(id))
        )
    ];
};

const findByRecipeIds = (
    recipeIds,
    transaction
) => {
    const ids = normalizeIds(recipeIds);

    if (ids.length === 0) {
        return Promise.resolve([]);
    }

    return RecipeMetadata.findAll({
        where: {
            recipeId: {
                [Op.in]: ids
            }
        },
        attributes: [
            'recipeId',
            'durationMinutes',
            'difficulty',
            'metadataSource',
            'verifiedAt'
        ],
        transaction
    });
};

const findByRecipeId = (
    recipeId,
    transaction
) => {
    return RecipeMetadata.findByPk(
        String(recipeId),
        { transaction }
    );
};

const saveEstimate = async ({
    recipeId,
    durationMinutes,
    difficulty,
    metadataSource,
    force = false
}) => {
    const [record, created] =
        await RecipeMetadata.findOrCreate({
            where: {
                recipeId: String(recipeId)
            },
            defaults: {
                recipeId: String(recipeId),
                durationMinutes,
                difficulty,
                metadataSource,
                verifiedAt: null
            }
        });

    if (created) {
        return {
            record,
            saved: true
        };
    }

    const existingSource = String(
        record.metadataSource ?? ''
    );

    const isExistingEstimate =
        /^GROQ_ESTIMATE_(LOW|MEDIUM|HIGH)$/u
            .test(existingSource);

    const hasExistingValues =
        record.durationMinutes !== null ||
        record.difficulty !== null;

    if (
        record.verifiedAt ||
        (
            hasExistingValues &&
            !isExistingEstimate
        ) ||
        (
            existingSource &&
            !isExistingEstimate
        )
    ) {
        return {
            record,
            saved: false
        };
    }

    if (isExistingEstimate && !force) {
        return {
            record,
            saved: false
        };
    }

    await record.update({
        durationMinutes,
        difficulty,
        metadataSource,
        verifiedAt: null
    });

    return {
        record,
        saved: true
    };
};

export default {
    findByRecipeIds,
    findByRecipeId,
    saveEstimate
};
