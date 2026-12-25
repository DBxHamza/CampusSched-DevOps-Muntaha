import { cookies } from "next/headers";
import { redirect } from "next/navigation";
import { prisma } from "@/lib/db";
import { SESSION_COOKIE, readSession } from "@/lib/auth";
import LogoutButton from "./LogoutButton";

export const dynamic = "force-dynamic";

export default async function Dashboard() {
  const session = readSession((await cookies()).get(SESSION_COOKIE)?.value);
  if (!session) redirect("/login");
  const user = await prisma.user.findUnique({ where: { id: session.uid } });
  if (!user) redirect("/login");

  return (
    <main>
      <div className="card">
        <h1>Signed in</h1>
        <p className="sub">The database confirmed your login.</p>
        <dl>
          <dt>Name</dt><dd>{user.name}</dd>
          <dt>Email</dt><dd>{user.email}</dd>
          <dt>Role</dt><dd>{user.role}</dd>
        </dl>
        <LogoutButton />
        <p className="note">Demo edition: the full timetable application is not included.</p>
      </div>
    </main>
  );
}
