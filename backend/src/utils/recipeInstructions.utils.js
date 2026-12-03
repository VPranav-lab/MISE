
const HTML_ENTITIES = {
    nbsp: ' ',
    amp: '&',
    quot: '"',
    apos: "'",
    lt: '<',
    gt: '>',
    deg: '°',
    frac12: '½',
    frac14: '¼',
    frac34: '¾',
    ndash: '–',
    mdash: '—',
    rsquo: '’',
    lsquo: '‘',
    rdquo: '”',
    ldquo: '“'
};

const normalizeInstructionText = (value) => {
    if (typeof value !== 'string') {
        return '';
    }

    return value
        .replace(/<br\s*\/?>/gi, '\n')
        .replace(/<li\b[^>]*>/gi, '\n• ')
        .replace(
            /<\/?(?:p|div|ul|ol|h[1-6])\b[^>]*>/gi,
            '\n\n'
        )
        .replace(/<\/li\s*>/gi, '\n')
        .replace(
            /<\/?(?:b|strong|i|em|span|a|u|small|sup|sub)\b[^>]*>/gi,
            ''
        )
        .replace(
            /&(#x[\da-f]+|#\d+|nbsp|amp|quot|apos|lt|gt|deg|frac12|frac14|frac34|ndash|mdash|rsquo|lsquo|rdquo|ldquo);/gi,
            (match, entity) => {
                if (!entity.startsWith('#')) {
                    return HTML_ENTITIES[entity.toLowerCase()];
                }

                const hex = entity[1].toLowerCase() === 'x';

                const code = Number.parseInt(
                    entity.slice(hex ? 2 : 1),
                    hex ? 16 : 10
                );

                return code > 0 &&
                    code <= 0x10ffff &&
                    !(code >= 0xd800 && code <= 0xdfff)
                    ? String.fromCodePoint(code)
                    : match;
            }
        )
        .replace(/\r\n?/g, '\n')
        .replace(/[\t\u00a0 ]+/g, ' ')
        .replace(/ *\n */g, '\n')
        .replace(/\n{3,}/g, '\n\n')
        .trim();
};

const NUMBERED_STEP =
    /^(?:step\s+(\d{1,3})(?:[.):]\s*|\s*[-–—]\s*|\s*$)|(?:\((\d{1,3})\)|(\d{1,3})[.):])(?:\s+|$))/i;

const BULLET = /^(?:[•●▪]\s*|[-*]\s+)/;

const getNumber = (line) => {
    const match = line.match(NUMBERED_STEP);

    if (!match) {
        return null;
    }

    return Number(
        match[1] ?? match[2] ?? match[3]
    );
};

const expandInlineSteps = (text) => {
    if (!/^step\s+1\s*[.):\-–—]/i.test(text)) {
        return text;
    }

    return text.replace(
        /([.!?])([ \t]+)(?=step\s+\d{1,3}\s*[.):\-–—])/gi,
        '$1\n'
    );
};

const splitRecipeInstructions = (rawInstructions) => {
    const normalized = normalizeInstructionText(rawInstructions);

    if (!normalized) {
        return [];
    }

    const lines = expandInlineSteps(normalized).split('\n');

    const numbers = lines
        .map(getNumber)
        .filter((number) => number !== null);

    const isHeading = (line) =>
        !NUMBERED_STEP.test(line) &&
        !BULLET.test(line) &&
        /^[^.!?]{1,80}:$/.test(line);

    let previousNumber = 0;
    let sectionBoundary = false;
    let validNumbering = true;

    for (const line of lines) {
        if (isHeading(line)) {
            sectionBoundary = true;
        }

        const number = getNumber(line);

        if (number === null) {
            continue;
        }

        if (
            number !== previousNumber + 1 &&
            !(sectionBoundary && number === 1)
        ) {
            validNumbering = false;
        }

        previousNumber = number;
        sectionBoundary = false;
    }

    const useNumbering =
        numbers.length >= 2 &&
        numbers[0] === 1 &&
        validNumbering;

    const blocks = [];

    let current = [];
    let pendingBlank = false;
    let explicit = false;

    const headingOnly = () =>
        current.length === 1 &&
        isHeading(current[0]);

    const flush = () => {
        const instruction = current.join('\n').trim();

        if (instruction) {
            blocks.push(instruction);
        }

        current = [];
        pendingBlank = false;
    };

    for (const [index, line] of lines.entries()) {
        if (!line) {
            pendingBlank = true;
            continue;
        }

        if (isHeading(line)) {
            const nextLine =
                lines.slice(index + 1).find(Boolean) ?? '';

            if (
                pendingBlank ||
                (useNumbering && NUMBERED_STEP.test(nextLine)) ||
                BULLET.test(nextLine)
            ) {
                flush();
                current.push(line);
                explicit = false;
                continue;
            }
        }

        const numbered =
            useNumbering && NUMBERED_STEP.test(line);

        const bullet = BULLET.test(line);

        if (numbered || (bullet && !useNumbering)) {
            if (!headingOnly()) {
                flush();
            }

            pendingBlank = false;
            explicit = true;

            const content = line
                .replace(
                    numbered ? NUMBERED_STEP : BULLET,
                    ''
                )
                .trim();

            if (content) {
                current.push(content);
            }

            continue;
        }

        if (
            pendingBlank &&
            !explicit &&
            !headingOnly()
        ) {
            flush();
        }

        if (pendingBlank && current.length) {
            current.push('');
        }

        current.push(line);
        pendingBlank = false;
    }

    flush();

    return blocks.map((instruction, index) => ({
        stepNumber: index + 1,
        title: null,
        instruction
    }));
};

export {
    normalizeInstructionText,
    splitRecipeInstructions
};
