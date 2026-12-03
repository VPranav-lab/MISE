
import ingredientRepository from '../repositories/ingredient.repository.js';

const normalizeIngredientName = (name) => {
    return name
        .normalize('NFKC')
        .trim()
        .replace(/\s+/g, ' ')
        .toLowerCase();
};

const matchIngredient = async (name, transaction) => {
    const normalizedName = normalizeIngredientName(name);

    if (
        normalizedName.length === 0 ||
        normalizedName.length > 150
    ) {
        return null;
    }

    const canonicalIngredient =
        await ingredientRepository.findByCanonicalName(
            normalizedName,
            transaction
        );

    if (canonicalIngredient) {
        return canonicalIngredient;
    }

    return ingredientRepository.findByAlias(
        normalizedName,
        transaction
    );
};

export default {
    normalizeIngredientName,
    matchIngredient
};
