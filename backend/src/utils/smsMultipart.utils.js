
export const MAX_SMS_MESSAGE_LENGTH = 400;

const BODY_LIMIT = 340;

export const splitSmsMessage = (
    message,
    eventId
) => {
    if (
        typeof message !== 'string' ||
        !message.trim()
    ) {
        throw new Error(
            'SMS message is required'
        );
    }

    const id = String(eventId);

    if (!/^[1-9]\d{0,19}$/.test(id)) {
        throw new Error(
            'Invalid notification event identifier'
        );
    }

    if (
        message.length <=
        MAX_SMS_MESSAGE_LENGTH
    ) {
        return [message];
    }

    const chunks = [];

    let offset = 0;

    while (offset < message.length) {
        let end = Math.min(
            offset + BODY_LIMIT,
            message.length
        );

        // Avoid splitting UTF-16 surrogate pairs.
        if (
            end < message.length &&
            /[\uDC00-\uDFFF]/.test(message[end]) &&
            /[\uD800-\uDBFF]/.test(message[end - 1])
        ) {
            end -= 1;
        }

        // Prefer a line boundary when practical.
        if (end < message.length) {
            const newline =
                message.lastIndexOf(
                    '\n',
                    end - 1
                );

            if (
                newline >=
                offset + Math.floor(BODY_LIMIT / 2)
            ) {
                end = newline + 1;
            }
        }

        chunks.push(
            message.slice(offset, end)
        );

        offset = end;
    }

    return chunks.map((chunk, index) => {
        const part =
            `MISE #${id} ` +
            `(${index + 1}/${chunks.length})\n` +
            chunk;

        if (
            part.length >
            MAX_SMS_MESSAGE_LENGTH
        ) {
            throw new Error(
                'SMS part exceeds message limit'
            );
        }

        return part;
    });
};
