export default defineEventHandler(async event => subscription(event, await currentEmail(event)))
