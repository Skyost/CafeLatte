/**
 * List the establishments linked to the authenticated teacher. Return public labels and portal URLs
 * without the stored device credentials.
 */
export default defineEventHandler(async event => teacherStatus(event, await currentEmail(event)))
