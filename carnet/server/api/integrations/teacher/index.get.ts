export default defineEventHandler(async event => teacherStatus(event, await currentEmail(event)))
