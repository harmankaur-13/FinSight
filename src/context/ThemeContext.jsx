import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';

const ThemeContext = createContext();

export const STORAGE_KEY_THEME = 'finsight_theme';

/**
 * Reads stored theme preference from localStorage.
 * Strict requirement: On fresh install / no saved preference, default to 'light' (NOT system).
 *
 * @returns {'light' | 'dark' | 'system'}
 */
export function getStoredThemePreference() {
  try {
    if (typeof localStorage === 'undefined') return 'light';
    const savedTheme = localStorage.getItem(STORAGE_KEY_THEME);
    if (savedTheme === 'light' || savedTheme === 'dark' || savedTheme === 'system') {
      return savedTheme;
    }
  } catch (e) {
    // Ignore localStorage read errors
  }
  return 'light';
}

/**
 * Checks system appearance via window.matchMedia.
 *
 * @returns {'light' | 'dark'}
 */
export function getSystemTheme() {
  const win = typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null);
  if (win && typeof win.matchMedia === 'function') {
    return win.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  }
  return 'light';
}

/**
 * Resolves the effective visual appearance ('light' | 'dark') based on user preference.
 *
 * @param {'light' | 'dark' | 'system'} preference
 * @returns {'light' | 'dark'}
 */
export function resolveEffectiveTheme(preference) {
  if (preference === 'dark') return 'dark';
  if (preference === 'system') return getSystemTheme();
  return 'light';
}

export function ThemeProvider({ children }) {
  // 1. User's chosen mode: 'light' | 'dark' | 'system' (defaults to 'light' on fresh install)
  const [themePreference, setThemePreferenceState] = useState(() => getStoredThemePreference());

  // 2. Active visual theme applied to UI elements: 'light' | 'dark'
  const [resolvedTheme, setResolvedTheme] = useState(() => resolveEffectiveTheme(themePreference));

  // 3. System theme listener: updates the application automatically ONLY when 'system' is selected
  useEffect(() => {
    const win = typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null);
    if (!win || typeof win.matchMedia !== 'function') return;

    const mediaQuery = win.matchMedia('(prefers-color-scheme: dark)');
    const handleSystemThemeChange = (e) => {
      // Update application automatically ONLY when 'system' mode is active
      if (themePreference === 'system') {
        setResolvedTheme(e.matches ? 'dark' : 'light');
      }
    };

    if (mediaQuery.addEventListener) {
      mediaQuery.addEventListener('change', handleSystemThemeChange);
      return () => mediaQuery.removeEventListener('change', handleSystemThemeChange);
    } else if (mediaQuery.addListener) {
      mediaQuery.addListener(handleSystemThemeChange);
      return () => mediaQuery.removeListener(handleSystemThemeChange);
    }
  }, [themePreference]);

  // 4. Update preference and sync effective theme + localStorage
  const setTheme = useCallback((newPreference) => {
    if (newPreference === 'light' || newPreference === 'dark' || newPreference === 'system') {
      setThemePreferenceState(newPreference);
      setResolvedTheme(resolveEffectiveTheme(newPreference));
      try {
        if (typeof localStorage !== 'undefined') {
          localStorage.setItem(STORAGE_KEY_THEME, newPreference);
        }
      } catch (e) {
        // Ignore localStorage write errors
      }
    }
  }, []);

  // 5. Toggle theme: switches between light and dark directly
  const toggleTheme = useCallback(() => {
    setTheme(resolvedTheme === 'dark' ? 'light' : 'dark');
  }, [resolvedTheme, setTheme]);

  // 6. Synchronize document root attributes with resolved visual theme
  useEffect(() => {
    try {
      if (typeof document !== 'undefined') {
        const root = document.documentElement;
        root.setAttribute('data-theme', resolvedTheme);
        root.classList.toggle('dark', resolvedTheme === 'dark');
        root.style.colorScheme = resolvedTheme;
      }
    } catch (e) {
      // Ignore DOM errors
    }
  }, [resolvedTheme]);

  const isDark = resolvedTheme === 'dark';

  return (
    <ThemeContext.Provider
      value={{
        theme: resolvedTheme,             // 'light' | 'dark' (for styles, charts, icons)
        resolvedTheme,                    // 'light' | 'dark'
        themePreference,                  // 'light' | 'dark' | 'system' (user's setting)
        themeMode: themePreference,       // alias
        isDark,                           // boolean
        toggleTheme,
        setTheme
      }}
    >
      {children}
    </ThemeContext.Provider>
  );
}

export function useTheme() {
  const context = useContext(ThemeContext);
  if (!context) {
    throw new Error('useTheme must be used within a ThemeProvider');
  }
  return context;
}
