const cleanText = (value) => {
    return String(value ?? '')
        .replace(/\s+/g, ' ')
        .trim();
};

export const formatWorkspaceLabel = (
    context
) => {
    if (
        context.workspaceType === 'PERSONAL'
    ) {
        return 'MISE - Personal';
    }

    if (
        context.workspaceType === 'HOUSEHOLD'
    ) {
        const name = cleanText(
            context.workspaceName
        );

        if (!name) {
            throw new Error(
                'Household name is required'
            );
        }

        return `MISE - Household: ${name}`;
    }

    throw new Error(
        'Invalid notification workspace type'
    );
};


const shortenAlertName = (value, limit) => {
    const text = cleanText(value);

    if (text.length <= limit) {
        return text;
    }

    return text.slice(0, limit - 1)
        .replace(/[\uD800-\uDBFF]$/, '') + '…';
};

const getAlertSubject = (itemName) => {
    const name = shortenAlertName(
        itemName,
        150
    );

    const fullName = cleanText(itemName);

    const plural =
        /s$/i.test(fullName) &&
        !/(ss|us|is)$/i.test(fullName) &&
        !/\b(asparagus|hummus|couscous|molasses)$/i
            .test(fullName);

    return `${name} ${plural ? 'are' : 'is'}`;
};

export const formatLowStockAlertText = (
    itemName
) => {
    return `${getAlertSubject(itemName)} low in stock.`;
};

export const formatExpiryAlertText = (
    itemName,
    expiryDate,
    days = null
) => {
    let when = `on ${expiryDate}`;

    if (days === 0) {
        when = 'today';
    } else if (days === 1) {
        when = 'tomorrow';
    } else if (days === 2) {
        when = 'the day after tomorrow';
    } else if (
        Number.isInteger(days) &&
        days > 2
    ) {
        when = `in ${days} days`;
    }

    return `${getAlertSubject(itemName)} expiring ${when}.`;
};

export const formatAlertMessage = (
    context,
    alert
) => {
    if (
        ![
            'LOW_STOCK',
            'EXPIRING_SOON'
        ].includes(alert.alertType)
    ) {
        throw new Error(
            'Unsupported SMS alert type'
        );
    }

    const message = cleanText(alert.message);

    if (!message) {
        throw new Error(
            'Alert message is required'
        );
    }

    const lines = [
        'MISE - Alert'
    ];

    if (
        context.workspaceType === 'HOUSEHOLD'
    ) {
        const name = shortenAlertName(
            context.workspaceName,
            100
        );

        if (!name) {
            throw new Error(
                'Household name is required'
            );
        }

        lines.push(
            `Household: ${name}`
        );
    } else if (
        context.workspaceType !== 'PERSONAL'
    ) {
        throw new Error(
            'Invalid notification workspace type'
        );
    }

    lines.push(
        message,
        'Open MISE to view more.'
    );

    return lines.join('\n');
};


export const formatSmsQuantity = (
    quantity,
    unit
) => {
    const value = String(quantity).trim();

    if (
        !/^\d+(?:\.\d{1,3})?$/.test(value)
    ) {
        throw new Error(
            'Invalid SMS quantity'
        );
    }

    const formatted =
        value.includes('.')
            ? value
                .replace(/0+$/, '')
                .replace(/\.$/, '')
            : value;

    switch (unit) {
        case 'PIECES':
            return `${formatted} ${
                formatted === '1'
                    ? 'piece'
                    : 'pieces'
            }`;

        case 'PACKS':
            return `${formatted} ${
                formatted === '1'
                    ? 'pack'
                    : 'packs'
            }`;

        case 'KG':
            return `${formatted} kg`;

        case 'LITERS':
            return `${formatted} L`;

        default:
            throw new Error(
                'Unsupported SMS quantity unit'
            );
    }
};

export const formatDailyConsumptionMessage = (
    context,
    summary
) => {
    const lines = [
        formatWorkspaceLabel(context),
        '',
        `Daily consumption: ${summary.reportingDate}`,
        ''
    ];

    for (const item of summary.items) {
        const name = cleanText(item.itemName);

        if (!name) {
            throw new Error(
                'Consumption product name is required'
            );
        }

        lines.push(
            `${name}: ${formatSmsQuantity(
                item.quantity,
                item.unit
            )}`
        );
    }

    lines.push(
        '',
        `Total: ${summary.items.length} product/unit groups.`
    );

    return lines.join('\n');
};

export const formatMonthlyShoppingMessage = (
    context,
    summary
) => {
    const monthName = new Intl.DateTimeFormat(
        'en-GB',
        {
            month: 'long',
            year: 'numeric',
            timeZone: 'UTC'
        }
    ).format(
        new Date(
            Date.UTC(
                summary.year,
                summary.month - 1,
                1
            )
        )
    );

    const outstanding = summary.items.filter(
        (item) =>
            ['TO_BUY', 'CLAIMED'].includes(
                item.status
            )
    );

    const purchased = summary.items.filter(
        (item) =>
            [
                'PURCHASED_AWAITING_PANTRY',
                'RESTOCKED'
            ].includes(item.status)
    );

    const essential = outstanding.filter(
        (item) => item.priority === 'ESSENTIAL'
    );

    const optional = outstanding.filter(
        (item) => item.priority === 'OPTIONAL'
    );

    const lines = [
        formatWorkspaceLabel(context),
        '',
        `Monthly Shopping: ${monthName}`,
        '',
        `Planned: ${summary.items.length} | ` +
        `To buy: ${outstanding.length} | ` +
        `Purchased: ${purchased.length}`
    ];

    if (essential.length > 0) {
        lines.push('', 'ESSENTIAL');

        for (const item of essential) {
            lines.push(
                `${cleanText(item.name)}: ` +
                formatSmsQuantity(
                    item.quantity,
                    item.unit
                )
            );
        }
    }

    if (optional.length > 0) {
        lines.push('', 'OPTIONAL');

        for (const item of optional) {
            lines.push(
                `${cleanText(item.name)}: ` +
                formatSmsQuantity(
                    item.quantity,
                    item.unit
                )
            );
        }
    }

    if (outstanding.length === 0) {
        lines.push(
            '',
            'No outstanding purchases.'
        );
    }

    lines.push(
        '',
        'Open MISE to view your monthly plan.'
    );

    return lines.join('\n');
};