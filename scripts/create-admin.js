import dotenv from 'dotenv';
dotenv.config();
import { prisma } from '../src/config/prisma.js';
import bcrypt from 'bcrypt';

const run = async () => {
  const email = (process.argv[2] || 'admin@site.uz').toLowerCase();
  const pass = process.argv[3] || 'Admin123!';
  const exists = await prisma.user.findUnique({ where: { email } });
  if (exists) { console.log('Admin already exists'); process.exit(0); }
  const password = await bcrypt.hash(pass, 12);
  await prisma.user.create({ data: { email, password }});
  console.log(`Admin created: ${email} / ${pass}`);
  process.exit(0);
};
run().catch(e=>{ console.error(e); process.exit(1); });
