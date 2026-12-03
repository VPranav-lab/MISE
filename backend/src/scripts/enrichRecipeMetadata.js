
import 'dotenv/config';

import {
    connectDatabase,
    disconnectDatabase
} from '../config/database.js';

import recipeMetadataService
    from '../services/recipeMetadata.service.js';

const delay = (milliseconds) => {
    return new Promise((resolve) => {
        setTimeout(resolve, milliseconds);
    });
};

const main = async () => {
    const args = process.argv.slice(2);

    const force = args.includes('--force');

    const recipeIds = args.filter(
        (argument) => argument !== '--force'
    );

    if (recipeIds.length === 0) {
        console.error(
            'Usage: node src/scripts/enrichRecipeMetadata.js <recipeId> [recipeId...] [--force]'
        );

        process.exitCode = 1;
        return;
    }

    if (
        recipeIds.some(
            (id) => !/^\d{1,32}$/.test(id)
        )
    ) {
        console.error('One or more recipe IDs are invalid.');
        process.exitCode = 1;
        return;
    }

    let connected = false;
    let failed = false;

    try {
        await connectDatabase();
        connected = true;

        console.log('Starting recipe metadata enrichment...');
        console.log(`Recipes selected: ${recipeIds.length}`);

        for (
            let index = 0;
            index < recipeIds.length;
            index += 1
        ) {
            const recipeId = recipeIds[index];

            console.log(
                `\n[${index + 1}/${recipeIds.length}] Recipe ${recipeId}`
            );

            try {
                const result =
                    await recipeMetadataService
                        .estimateRecipeMetadata(
                            recipeId,
                            { force }
                        );

                console.log(
                    JSON.stringify(result, null, 2)
                );

            } catch (error) {
                failed = true;

                console.error(
                    '[METADATA ERROR]',
                    error.code || error.message
                );

                if (
                    error.code === 'GROQ_RATE_LIMITED'
                ) {
                    console.error(
                        'Groq rate limit reached. Remaining recipes were not processed.'
                    );

                    break;
                }
            }

            if (index < recipeIds.length - 1) {
                await delay(2000);
            }
        }

    } catch (error) {
        failed = true;

        console.error(
            '[SCRIPT ERROR]',
            error.message
        );

    } finally {
        if (connected) {
            await disconnectDatabase();
        }
    }

    if (failed) {
        process.exitCode = 1;
    } else {
        console.log(
            '\nRecipe metadata enrichment completed.'
        );
    }
};

main();
