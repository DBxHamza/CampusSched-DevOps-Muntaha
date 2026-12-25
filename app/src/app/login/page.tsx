"use client";

import { useState } from "react";

export default function LoginPage() {
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [emailError, setEmailError] = useState("");
  const [passwordError, setPasswordError] = useState("");
  const [formError, setFormError] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    setFormError("");
    const missingEmail = email.trim() === "";
    const missingPassword = password === "";
    setEmailError(missingEmail ? "Enter your email" : "");
    setPasswordError(missingPassword ? "Enter your password" : "");
    if (missingEmail || missingPassword) return;

    setBusy(true);
    try {
      const response = await fetch("/api/auth/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email, password }),
      });
      const body = (await response.json()) as { redirect?: string; error?: string };
      if (response.ok && body.redirect) {
        window.location.href = body.redirect;
        return;
      }
      setFormError(body.error ?? "Sign-in failed, please try again");
    } catch {
      setFormError("Sign-in failed, please try again");
    } finally {
      setBusy(false);
    }
  }

  return (
    <main>
      <form className="card" onSubmit={submit} noValidate>
        <h1>Welcome back</h1>
        <p className="sub">Sign in to CampusSched AI</p>

        <label htmlFor="email">Email</label>
        <input id="email" type="email" value={email} onChange={(e) => setEmail(e.target.value)} autoComplete="username" aria-invalid={!!emailError} />
        {emailError && <p id="email-error" className="error">{emailError}</p>}

        <label htmlFor="password">Password</label>
        <input id="password" type="password" value={password} onChange={(e) => setPassword(e.target.value)} autoComplete="current-password" aria-invalid={!!passwordError} />
        {passwordError && <p id="password-error" className="error">{passwordError}</p>}

        {formError && <p id="form-error" className="error form">{formError}</p>}
        <button type="submit" disabled={busy}>{busy ? "Signing in…" : "Sign in"}</button>
        <p className="note">Demo edition: only sign-in is included.</p>
      </form>
    </main>
  );
}
