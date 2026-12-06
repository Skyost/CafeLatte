export default defineEventHandler(async (event) => {
  const email = await currentEmail(event),
    input = event.context.input
  if (!input || !['entStart', 'deviceQr', 'devicePassword', 'devicePin', 'unlink', 'read', 'write', 'resource', 'library', 'categoryChoices', 'categorySet', 'warm'].includes(input.action))
    problem(400, 'Action inconnue.')
  if (input.action !== 'unlink') await requireSubscription(event, email)
  return teacherAction(event, email, input)
})
