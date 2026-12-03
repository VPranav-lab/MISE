
import { test } from 'node:test';
import assert from 'node:assert/strict';

import {
    allocateSharedRecipeStock
} from '../utils/recipeStockAllocation.utils.js';

const item = (id, quantity, options = {}) => ({
    id: String(id),

    unit: options.unit ?? 'KG',

    usableQuantity:
        options.usable ?? quantity,

    comparable:
        options.comparable ?? true,

    quantityInRecipeUnit:
        options.comparable === false
            ? null
            : quantity,

    expiringSoonQuantityInRecipeUnit:
        options.soon ?? '0.000',

    expiry: {
        earliestExpiryDate:
            options.date ?? null
    }
});

const line = (
    quantity,
    items,
    unit = 'KG',
    comparable = true
) => ({
    required: {
        quantity,
        unit,
        comparable
    },

    pantryItems: items,

    status: 'AVAILABLE',

    expiry: {
        expiringSoon: false,
        expiringSoonQuantity: '0.000'
    }
});

const allocate = (
    requirements,
    items,
    unit = 'KG'
) => allocateSharedRecipeStock(
    requirements.map(
        (quantity) => line(quantity, items, unit)
    )
);

const statuses = (rows) =>
    rows.map((row) => row.status);

const quantities = (rows) =>
    rows.map(
        (row) => row.available?.quantity ?? null
    );

test('200g plus 150g with 300g stock leaves exactly 50g missing', () => {
    const rows = allocate(
        ['0.200', '0.150'],
        [item(1, '0.300')]
    );

    assert.deepEqual(
        statuses(rows),
        ['AVAILABLE', 'PARTIALLY_AVAILABLE']
    );

    assert.deepEqual(
        quantities(rows),
        ['0.200', '0.100']
    );

    assert.equal(
        rows[1].missing.quantity,
        '0.050'
    );
});

test('exact combined stock satisfies both requirements', () => {
    const rows = allocate(
        ['0.200', '0.150'],
        [item(1, '0.350')]
    );

    assert.deepEqual(
        statuses(rows),
        ['AVAILABLE', 'AVAILABLE']
    );

    assert.deepEqual(
        rows.map((row) => row.missing),
        [null, null]
    );
});

test('stock exhausted by first requirement leaves second missing', () => {
    const rows = allocate(
        ['0.200', '0.150'],
        [item(1, '0.200')]
    );

    assert.deepEqual(
        statuses(rows),
        ['AVAILABLE', 'MISSING']
    );

    assert.equal(
        rows[1].missing.quantity,
        '0.150'
    );
});

test('third repeated ingredient also shares the stock', () => {
    const rows = allocate(
        ['0.100', '0.100', '0.100'],
        [item(1, '0.250')]
    );

    assert.deepEqual(
        quantities(rows),
        ['0.100', '0.100', '0.050']
    );
});

test('multiple Pantry items contribute to one shared pool', () => {
    const rows = allocate(
        ['0.200', '0.150'],
        [
            item(1, '0.100'),
            item(2, '0.200')
        ]
    );

    assert.equal(
        rows[1].missing.quantity,
        '0.050'
    );
});

test('converted package contents can be allocated without reuse', () => {
    const rows = allocate(
        ['0.750', '0.500'],
        [
            item(1, '1.000', {
                unit: 'PACKS',
                usable: '2.000'
            })
        ]
    );

    assert.deepEqual(
        quantities(rows),
        ['0.750', '0.250']
    );

    assert.equal(
        rows[1].missing.quantity,
        '0.250'
    );
});

test('whole pieces are allocated exactly', () => {
    const rows = allocate(
        ['2.000', '3.000'],
        [
            item(1, '4.000', {
                unit: 'PIECES'
            })
        ],
        'PIECES'
    );

    assert.equal(
        rows[1].missing.quantity,
        '1.000'
    );
});

test('expiring stock is allocated before fresh stock', () => {
    const rows = allocate(
        ['0.200', '0.150'],
        [
            item(1, '0.500'),

            item(2, '0.300', {
                soon: '0.300',
                date: '2026-12-04'
            })
        ]
    );

    assert.equal(
        rows[0].expiry.expiringSoonQuantity,
        '0.200'
    );

    assert.equal(
        rows[1].expiry.expiringSoonQuantity,
        '0.100'
    );

    assert.equal(
        rows[0].pantryItems[0]
            .allocatedQuantityInRecipeUnit,
        '0.000'
    );
});

test('expired-only stock is excluded from a shared usable pool', () => {
    const rows = allocate(
        ['0.200', '0.150'],
        [
            item(1, '0.000'),
            item(2, '0.200')
        ]
    );

    assert.equal(
        rows[1].missing.quantity,
        '0.150'
    );
});

test('incompatible positive stock prevents claiming exact shortage', () => {
    const rows = allocate(
        ['0.200', '0.150'],
        [
            item(1, '0.300'),

            item(2, '2.000', {
                unit: 'PIECES',
                comparable: false
            })
        ]
    );

    assert.deepEqual(
        statuses(rows),
        ['AVAILABLE', 'QUANTITY_UNVERIFIED']
    );

    assert.equal(rows[1].missing, null);
});

test('shared requirements in different units remain unverified', () => {
    const items = [
        item(1, '1.000')
    ];

    const rows = allocateSharedRecipeStock([
        line('0.200', items),
        line('1.000', items, 'PACKS')
    ]);

    assert.deepEqual(
        statuses(rows),
        [
            'QUANTITY_UNVERIFIED',
            'QUANTITY_UNVERIFIED'
        ]
    );

    assert.deepEqual(
        quantities(rows),
        [null, null]
    );
});

test('unknown measure sharing the same stock is not allocated twice', () => {
    const items = [
        item(1, '1.000')
    ];

    const rows = allocateSharedRecipeStock([
        line('0.200', items),
        line(null, items, null, false)
    ]);

    assert.deepEqual(
        statuses(rows),
        [
            'QUANTITY_UNVERIFIED',
            'QUANTITY_UNVERIFIED'
        ]
    );
});

test('overlapping but non-identical pools are conservatively unverified', () => {
    const rows = allocateSharedRecipeStock([
        line(
            '0.200',
            [
                item(1, '1.000'),
                item(2, '1.000')
            ]
        ),

        line(
            '0.200',
            [item(1, '1.000')]
        )
    ]);

    assert.deepEqual(
        statuses(rows),
        [
            'QUANTITY_UNVERIFIED',
            'QUANTITY_UNVERIFIED'
        ]
    );
});

test('unrelated ingredients keep their existing results', () => {
    const original = [
        line(
            '0.200',
            [item(1, '1.000')]
        ),

        line(
            '0.150',
            [item(2, '1.000')]
        )
    ];

    assert.deepEqual(
        allocateSharedRecipeStock(original),
        original
    );
});

test('input is not mutated and repeated calls are independent', () => {
    const original = [
        '0.200',
        '0.150'
    ].map((quantity) =>
        line(
            quantity,
            [item(1, '0.300')]
        )
    );

    const snapshot = JSON.stringify(original);

    const first = allocateSharedRecipeStock(
        original
    );

    assert.equal(
        JSON.stringify(original),
        snapshot
    );

    assert.deepEqual(
        allocateSharedRecipeStock(original),
        first
    );
});

test('large aggregate stock stays exact without Number arithmetic', () => {
    const rows = allocate(
        [
            '999999999.999',
            '999999999.999'
        ],
        [
            item(1, '1999999999.997')
        ]
    );

    assert.equal(
        rows[1].missing.quantity,
        '0.001'
    );
});
