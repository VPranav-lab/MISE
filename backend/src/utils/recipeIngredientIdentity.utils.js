
const normalizeRecipeIngredientName = (value) => {
    return String(value ?? '')
        .normalize('NFKC')
        .trim()
        .replace(/\s+/gu, ' ')
        .toLowerCase();
};

const EQUIVALENT_NAME_GROUPS = [
    ['egg', 'eggs'],
    ['onion', 'onions'],
    ['red onion', 'red onions'],
    ['white onion', 'white onions'],
    ['brown onion', 'brown onions'],
    ['shallot', 'shallots'],
    ['tomato', 'tomatoes'],
    ['potato', 'potatoes'],
    ['sweet potato', 'sweet potatoes'],
    ['carrot', 'carrots'],
    ['lemon', 'lemons'],
    ['lime', 'limes'],
    ['apple', 'apples'],
    ['banana', 'bananas'],
    ['orange', 'oranges'],
    ['avocado', 'avocados'],
    ['cucumber', 'cucumbers'],
    ['aubergine', 'aubergines', 'eggplant', 'eggplants'],
    ['courgette', 'courgettes', 'zucchini', 'zucchinis'],
    ['chickpea', 'chickpeas', 'garbanzo bean', 'garbanzo beans'],
    ['spring onion', 'spring onions', 'scallion', 'scallions'],
    ['bell pepper', 'bell peppers'],
    ['red bell pepper', 'red bell peppers'],
    ['green bell pepper', 'green bell peppers'],
    ['yellow bell pepper', 'yellow bell peppers'],
    ['mushroom', 'mushrooms'],
    ['chicken breast', 'chicken breasts'],
    ['chicken thigh', 'chicken thighs']
];

const groupByName = new Map();

for (const group of EQUIVALENT_NAME_GROUPS) {
    for (const name of group) {
        groupByName.set(name, group);
    }
}

const getEquivalentIngredientNames = (value) => {
    const name = normalizeRecipeIngredientName(value);

    return name
        ? [...(groupByName.get(name) ?? [name])]
        : [];
};

const extendIngredientLookup = (lookup) => {
    const extended = new Map(lookup);

    for (const group of EQUIVALENT_NAME_GROUPS) {
        const identities = new Map();

        for (const name of group) {
            const match = lookup.get(name);

            if (match?.ingredient?.id != null) {
                identities.set(
                    String(match.ingredient.id),
                    match
                );
            }
        }

        if (identities.size !== 1) {
            continue;
        }

        const [match] = identities.values();

        for (const name of group) {
            if (!extended.has(name)) {
                extended.set(name, {
                    ingredient: match.ingredient,
                    matchMethod: 'CONTROLLED_SYNONYM'
                });
            }
        }
    }

    return extended;
};

const getUncataloguedIngredientKey = (value, lookup) => {
    const name = normalizeRecipeIngredientName(value);
    const group = groupByName.get(name);

    if (
        group &&
        group.every((member) => !lookup.has(member))
    ) {
        return `group:${group[0]}`;
    }

    return `name:${name}`;
};

export {
    normalizeRecipeIngredientName,
    getEquivalentIngredientNames,
    extendIngredientLookup,
    getUncataloguedIngredientKey
};
