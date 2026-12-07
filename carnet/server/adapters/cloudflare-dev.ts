// `nuxt dev` emulates a Worker inside Node: D1 comes from Wrangler's binding proxy, while SMTP keeps
// the Node transport because Cloudflare sockets only exist in the real runtime.
export { clientAddress, database } from './d1'
export { fileStore } from './r2'
export { smtpSender } from './nodemailer'
