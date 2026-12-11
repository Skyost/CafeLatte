/** Recognise explicit notices without interpreting lesson or homework prose. */
const cancellation = /^(?:cours\s+)?annul[ée]e?$/iu
const scheduleLabel = /^(?:(?:cours\s+)?(?:annul[ée]|d[ée]plac[ée]|report[ée]|remplac[ée]|modifi[ée]|maintenu|exceptionnel)|(?:professeur|classe)\s+absente?|abs\.?\s+(?:personnelle|administrative)|sortie pédagogique)$/iu

/** A provider may attach a reason (e.g. “Classe absente”) to a cancelled slot. */
export function timetableStatus(label?: string, cancelled = false) {
  const notice = label?.trim()
  const isCancellation = cancellation.test(notice || '')
  return {
    sourceStatus: cancelled || isCancellation ? 'cancelled' : 'active',
    ...(notice && {
      sourceStatusLabel: (cancelled && !isCancellation ? 'Cours annulé · ' + notice : notice).slice(0, 200)
    })
  }
}

/** PRONOTE exports the school's notice before the subject and repeats it on the first description line. */
export function calendarHeading(summary: string, description: string, categories: string[] = []) {
  const firstLine = description.trimStart().split(/\r?\n/, 1)[0]?.trim() || ''
  const prefix = /^([^:\n<>]{1,160}?)\s*:\s*(\S[\s\S]*)$/u.exec(summary)
  if (prefix) {
    const label = prefix[1]!.trim()
    if (label === firstLine || scheduleLabel.test(label)) {
      return { title: prefix[2]!, label }
    }
  }
  const category = categories.map(value => value.replace(/^cours\s*[-–]\s*/iu, '').trim()).find(value => scheduleLabel.test(value))
  return { title: summary, label: scheduleLabel.test(firstLine) ? firstLine : category }
}
