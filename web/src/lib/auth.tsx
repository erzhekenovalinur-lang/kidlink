'use client';

import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { onAuthStateChanged, type User } from 'firebase/auth';
import { auth } from './firebase';

interface AuthState { user: User | null; loading: boolean; refresh: () => void }
const Ctx = createContext<AuthState>({ user: null, loading: true, refresh: () => undefined });

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState(true);
  const [tick, setTick] = useState(0);

  useEffect(() => onAuthStateChanged(auth, (u) => { setUser(u); setLoading(false); }), []);
  // После подтверждения email пользователь тот же объект, поэтому перерисовку просим вручную.
  void tick;
  return <Ctx.Provider value={{ user, loading, refresh: () => setTick((t) => t + 1) }}>{children}</Ctx.Provider>;
}

export const useAuth = () => useContext(Ctx);
