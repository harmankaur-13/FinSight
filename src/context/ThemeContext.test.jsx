import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import React from 'react';
import { renderToString } from 'react-dom/server';
import {
  ThemeProvider,
  useTheme,
  STORAGE_KEY_THEME,
  getStoredThemePreference,
  resolveEffectiveTheme,
  getSystemTheme
} from './ThemeContext.jsx';

// Simple consumer component to inspect context values in tests
function ThemeConsumer() {
  const { theme, resolvedTheme, themePreference, isDark } = useTheme();
  return (
    <div
      data-testid="theme-container"
      data-theme={theme}
      data-resolved={resolvedTheme}
      data-preference={themePreference}
      data-is-dark={String(isDark)}
    >
      Theme: {theme} | Preference: {themePreference}
    </div>
  );
}

describe('Theme System — Light Mode Default & 3-Way Mode (Light, Dark, System)', () => {
  let mockStorage = {};
  let mediaQueryListeners = [];
  let mediaMatches = false;

  beforeEach(() => {
    vi.restoreAllMocks();
    mockStorage = {};
    mediaQueryListeners = [];
    mediaMatches = false;

    // Mock localStorage
    vi.stubGlobal('localStorage', {
      getItem: vi.fn((key) => mockStorage[key] || null),
      setItem: vi.fn((key, val) => {
        mockStorage[key] = String(val);
      }),
      removeItem: vi.fn((key) => {
        delete mockStorage[key];
      }),
      clear: vi.fn(() => {
        mockStorage = {};
      })
    });

    // Mock window.matchMedia
    const createMatchMedia = (query) => ({
      matches: mediaMatches,
      media: query,
      onchange: null,
      addListener: vi.fn((cb) => mediaQueryListeners.push(cb)),
      removeListener: vi.fn((cb) => {
        mediaQueryListeners = mediaQueryListeners.filter((l) => l !== cb);
      }),
      addEventListener: vi.fn((evt, cb) => mediaQueryListeners.push(cb)),
      removeEventListener: vi.fn((evt, cb) => {
        mediaQueryListeners = mediaQueryListeners.filter((l) => l !== cb);
      }),
      dispatchEvent: vi.fn()
    });

    const matchMediaMock = vi.fn().mockImplementation(createMatchMedia);
    vi.stubGlobal('matchMedia', matchMediaMock);
    vi.stubGlobal('window', {
      matchMedia: matchMediaMock
    });
  });

  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('Requirement 1: Fresh installation defaults strictly to Light mode even when OS prefers dark', () => {
    // OS reports dark mode
    mediaMatches = true;

    // No preference in localStorage (fresh user)
    expect(localStorage.getItem(STORAGE_KEY_THEME)).toBeNull();

    // getStoredThemePreference must return 'light'
    const stored = getStoredThemePreference();
    expect(stored).toBe('light');

    // Effective theme must resolve to 'light'
    const effective = resolveEffectiveTheme(stored);
    expect(effective).toBe('light');

    // Rendering with ThemeProvider must yield light theme
    const html = renderToString(
      <ThemeProvider>
        <ThemeConsumer />
      </ThemeProvider>
    );

    expect(html).toContain('data-theme="light"');
    expect(html).toContain('data-preference="light"');
    expect(html).toContain('data-is-dark="false"');
  });

  it('Requirement 2: Explicit Dark preference persists persistently', () => {
    mockStorage[STORAGE_KEY_THEME] = 'dark';

    const stored = getStoredThemePreference();
    expect(stored).toBe('dark');

    const effective = resolveEffectiveTheme('dark');
    expect(effective).toBe('dark');

    const html = renderToString(
      <ThemeProvider>
        <ThemeConsumer />
      </ThemeProvider>
    );

    expect(html).toContain('data-theme="dark"');
    expect(html).toContain('data-preference="dark"');
    expect(html).toContain('data-is-dark="true"');
  });

  it('Requirement 3: Explicit Light preference persists persistently', () => {
    // OS reports dark mode, but user explicitly saved 'light'
    mediaMatches = true;
    mockStorage[STORAGE_KEY_THEME] = 'light';

    const stored = getStoredThemePreference();
    expect(stored).toBe('light');

    const effective = resolveEffectiveTheme('light');
    expect(effective).toBe('light');

    const html = renderToString(
      <ThemeProvider>
        <ThemeConsumer />
      </ThemeProvider>
    );

    expect(html).toContain('data-theme="light"');
    expect(html).toContain('data-preference="light"');
    expect(html).toContain('data-is-dark="false"');
  });

  it('Requirement 4: System mode resolves according to OS matchMedia', () => {
    // Case A: System mode with OS Light
    mediaMatches = false;
    mockStorage[STORAGE_KEY_THEME] = 'system';
    expect(resolveEffectiveTheme('system')).toBe('light');

    // Case B: System mode with OS Dark
    mediaMatches = true;
    expect(getSystemTheme()).toBe('dark');
    expect(resolveEffectiveTheme('system')).toBe('dark');

    const html = renderToString(
      <ThemeProvider>
        <ThemeConsumer />
      </ThemeProvider>
    );

    expect(html).toContain('data-theme="dark"');
    expect(html).toContain('data-preference="system"');
    expect(html).toContain('data-is-dark="true"');
  });

  it('Requirement 5: Safely handles corrupted or legacy localStorage values by falling back to Light', () => {
    mockStorage[STORAGE_KEY_THEME] = 'invalid_theme_string';
    expect(getStoredThemePreference()).toBe('light');

    mockStorage[STORAGE_KEY_THEME] = '';
    expect(getStoredThemePreference()).toBe('light');

    mockStorage[STORAGE_KEY_THEME] = 'undefined';
    expect(getStoredThemePreference()).toBe('light');
  });

  it('Requirement 6: Preserves existing saved preferences without overwriting on read', () => {
    mockStorage[STORAGE_KEY_THEME] = 'dark';
    getStoredThemePreference();
    expect(mockStorage[STORAGE_KEY_THEME]).toBe('dark');

    mockStorage[STORAGE_KEY_THEME] = 'system';
    getStoredThemePreference();
    expect(mockStorage[STORAGE_KEY_THEME]).toBe('system');
  });

  it('Requirement 7: System mode tracks OS switches dynamically while explicit Light/Dark ignore OS switches', () => {
    // Start with OS Light
    mediaMatches = false;
    expect(resolveEffectiveTheme('system')).toBe('light');
    expect(resolveEffectiveTheme('light')).toBe('light');
    expect(resolveEffectiveTheme('dark')).toBe('dark');

    // OS switches to Dark -> only 'system' tracks it
    mediaMatches = true;
    expect(resolveEffectiveTheme('system')).toBe('dark');
    expect(resolveEffectiveTheme('light')).toBe('light');
    expect(resolveEffectiveTheme('dark')).toBe('dark');

    // OS switches back to Light -> only 'system' tracks it
    mediaMatches = false;
    expect(resolveEffectiveTheme('system')).toBe('light');
    expect(resolveEffectiveTheme('light')).toBe('light');
    expect(resolveEffectiveTheme('dark')).toBe('dark');
  });
});
