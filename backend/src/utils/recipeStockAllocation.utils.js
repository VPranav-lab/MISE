
const SCALE = 1000n;

const readQuantity = (value) => {
    const text = String(value ?? '0');

    if (!/^\d+(?:\.\d{1,3})?$/u.test(text)) {
        throw new TypeError('Invalid stock allocation quantity');
    }

    const [whole, fraction = ''] = text.split('.');

    return BigInt(whole) * SCALE +
        BigInt(fraction.padEnd(3, '0'));
};

const formatQuantity = (value) =>
    `${value / SCALE}.${String(value % SCALE).padStart(3, '0')}`;

const min = (a, b) => a < b ? a : b;

const positiveItems = (match) =>
    (match.pantryItems ?? []).filter(
        (item) => readQuantity(item.usableQuantity) > 0n
    );

const getSharedGroups = (matches) => {
    const byItem = new Map();

    const itemIds = matches.map((match, index) => {
        const ids = new Set(
            positiveItems(match).map(
                (item) => String(item.id)
            )
        );

        for (const id of ids) {
            if (!byItem.has(id)) {
                byItem.set(id, []);
            }

            byItem.get(id).push(index);
        }

        return ids;
    });

    const visited = new Set();
    const groups = [];

    for (let index = 0; index < matches.length; index += 1) {
        if (visited.has(index)) {
            continue;
        }

        const group = [index];

        visited.add(index);

        for (
            let cursor = 0;
            cursor < group.length;
            cursor += 1
        ) {
            for (const id of itemIds[group[cursor]]) {
                for (const neighbor of byItem.get(id)) {
                    if (!visited.has(neighbor)) {
                        visited.add(neighbor);
                        group.push(neighbor);
                    }
                }
            }
        }

        if (group.length > 1) {
            groups.push(
                group.sort((a, b) => a - b)
            );
        }
    }

    return groups;
};

const markAmbiguous = (match, reason) => ({
    ...match,

    status: 'QUANTITY_UNVERIFIED',

    available: null,

    missing: null,

    expiry: {
        ...match.expiry,
        expiringSoonQuantity: null
    },

    allocation: {
        mode: 'SHARED_STOCK',
        reason,
        allocatedQuantity: null
    }
});

const buildPool = (match) => {
    const pool = new Map();

    for (const item of positiveItems(match)) {
        if (
            !item.comparable ||
            item.quantityInRecipeUnit == null
        ) {
            continue;
        }

        const amount = readQuantity(
            item.quantityInRecipeUnit
        );

        const soon = min(
            amount,
            readQuantity(
                item.expiringSoonQuantityInRecipeUnit
            )
        );

        pool.set(String(item.id), {
            soon,
            other: amount - soon
        });
    }

    return pool;
};

const samePositiveItemSet = (first, second) => {
    const ids = new Set(
        positiveItems(first).map(
            (item) => String(item.id)
        )
    );

    const otherIds = new Set(
        positiveItems(second).map(
            (item) => String(item.id)
        )
    );

    return (
        ids.size === otherIds.size &&
        [...ids].every((id) => otherIds.has(id))
    );
};

const allocateMatch = (match, pool) => {
    const required = readQuantity(
        match.required.quantity
    );

    let remaining = required;
    let allocatedSoon = 0n;

    const allocations = new Map();

    const items = positiveItems(match)
        .filter((item) =>
            pool.has(String(item.id))
        )
        .sort((a, b) => {
            const dateA =
                a.expiry?.earliestExpiryDate ??
                '9999-12-31';

            const dateB =
                b.expiry?.earliestExpiryDate ??
                '9999-12-31';

            return (
                dateA.localeCompare(dateB) ||
                String(a.id).localeCompare(String(b.id))
            );
        });

    for (const bucket of ['soon', 'other']) {
        for (const item of items) {
            if (remaining === 0n) {
                break;
            }

            const id = String(item.id);
            const stock = pool.get(id);

            const amount = min(
                stock[bucket],
                remaining
            );

            if (amount === 0n) {
                continue;
            }

            stock[bucket] -= amount;
            remaining -= amount;

            const entry = allocations.get(id) ?? {
                total: 0n,
                soon: 0n
            };

            entry.total += amount;

            if (bucket === 'soon') {
                entry.soon += amount;
                allocatedSoon += amount;
            }

            allocations.set(id, entry);
        }
    }

    const allocated = required - remaining;

    const hasUnverifiedStock = positiveItems(match)
        .some((item) =>
            !item.comparable ||
            item.quantityInRecipeUnit == null
        );

    const status = remaining === 0n
        ? 'AVAILABLE'
        : hasUnverifiedStock
            ? 'QUANTITY_UNVERIFIED'
            : allocated > 0n
                ? 'PARTIALLY_AVAILABLE'
                : 'MISSING';

    const quantity = formatQuantity(allocated);

    return {
        ...match,

        status,

        available: {
            quantity,
            unit: match.required.unit
        },

        missing:
            remaining > 0n && !hasUnverifiedStock
                ? {
                    quantity: formatQuantity(remaining),
                    unit: match.required.unit
                }
                : null,

        expiry: {
            ...match.expiry,

            expiringSoon:
                allocatedSoon > 0n,

            expiringSoonQuantity:
                formatQuantity(allocatedSoon)
        },

        allocation: {
            mode: 'SHARED_STOCK',

            reason:
                remaining > 0n && hasUnverifiedStock
                    ? 'INCOMPATIBLE_STOCK_UNIT'
                    : null,

            allocatedQuantity: quantity
        },

        pantryItems: (match.pantryItems ?? []).map(
            (item) => {
                const entry = allocations.get(
                    String(item.id)
                );

                return {
                    ...item,

                    allocatedQuantityInRecipeUnit:
                        formatQuantity(
                            entry?.total ?? 0n
                        ),

                    allocatedExpiringSoonQuantityInRecipeUnit:
                        formatQuantity(
                            entry?.soon ?? 0n
                        )
                };
            }
        )
    };
};

const allocateSharedRecipeStock = (matches) => {
    const results = [...matches];

    for (const group of getSharedGroups(matches)) {
        const first = matches[group[0]];

        const unit = first.required?.unit;

        const sameUnit =
            Boolean(unit) &&
            group.every((index) =>
                matches[index].required?.comparable === true &&
                matches[index].required.unit === unit
            );

        const sameItems = group.every((index) =>
            samePositiveItemSet(
                first,
                matches[index]
            )
        );

        if (!sameUnit || !sameItems) {
            for (const index of group) {
                results[index] = markAmbiguous(
                    matches[index],

                    !sameUnit
                        ? 'SHARED_REQUIREMENTS_NOT_COMPARABLE'
                        : 'OVERLAPPING_STOCK_POOLS'
                );
            }

            continue;
        }

        const pool = buildPool(first);

        for (const index of group) {
            results[index] = allocateMatch(
                matches[index],
                pool
            );
        }
    }

    return results;
};

export {
    allocateSharedRecipeStock
};
